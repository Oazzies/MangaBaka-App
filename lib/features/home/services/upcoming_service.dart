import 'dart:math';

import 'package:flutter/material.dart' show DateUtils;
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

export 'package:mangabaka_app/features/home/models/upcoming_data.dart';
export 'package:mangabaka_app/features/home/models/upcoming_release.dart';

/// Joins upcoming works with their series and the user's library before showing them,
/// so covers never arrive late and a series the content rating rules out is never listed.
class UpcomingService {
  static final _logger = LoggingService.logger;

  final HomeService _home;
  final ProfileAuthService _auth;
  final LibraryService? _library;
  final DateTime Function() _now;

  UpcomingService({
    required HomeService home,
    required ProfileAuthService auth,
    LibraryService? library,
    DateTime Function()? now,
  }) : _home = home,
       _auth = auth,
       _library = library,
       _now = now ?? DateTime.now;

  /// The largest page the API gives, and as many ids as one series batch takes.
  static const int pageSize = 50;

  /// The furthest ahead the calendar looks.
  static const int maxDays = 365;

  static const int _atOnce = 4;

  Future<UpcomingData> first() => next(UpcomingData.empty);

  /// Throws on failure, leaving [current] usable for another try.
  Future<UpcomingData> next(UpcomingData current) async {
    if (!isStale(current)) return _further(current);
    var data = await _further(UpcomingData.empty);
    while (data.hasMore && data.rows <= current.rows) {
      data = await _further(data);
    }
    return data;
  }

  /// Once the day turns, the releases before it leave the front of the API's list and the rest
  /// move up, so counting on from [data] would skip some. The server's day may turn first.
  bool isStale(UpcomingData data) {
    final then = data.loadedAt;
    if (then == null) return false;
    final now = _now();
    return !DateUtils.isSameDay(then, now) ||
        !DateUtils.isSameDay(then.toUtc(), now.toUtc());
  }

  Future<UpcomingData> _further(UpcomingData current) async {
    final asked = _now();
    final page = _nextPage(current);
    final received = await _home.fetchUpcomingPage(page, limit: pageSize);
    return _join(
      current,
      received.items,
      asked: asked,
      rows: received.hasNext ? page * pageSize : received.total ?? current.rows,
      total: received.total,
      hasMore: received.hasNext,
    );
  }

  /// Everything out within [days] in one step: the first answer says how many pages there are,
  /// and the rest are asked for together. Throws on failure, like [next].
  Future<UpcomingData> through(UpcomingData known, int days) async {
    final current = isStale(known) ? UpcomingData.empty : known;
    final started = !identical(current, UpcomingData.empty);
    if (started && current.reaches(dayAfter(days))) return withLibrary(current);
    final asked = _now();
    // One more, for a server whose day started before or after the user's.
    final span = (days + 1).clamp(1, maxDays);
    Future<List<SeriesWork>> page(int number) async =>
        (await _home.fetchUpcomingPage(
          number,
          limit: pageSize,
          days: span,
        )).items;

    final from = _nextPage(current);
    final first = await _home.fetchUpcomingPage(
      from,
      limit: pageSize,
      days: span,
    );
    final within = first.total ?? 0;
    final last = (within / pageSize).ceil();
    final rest = await _inGroups([
      for (var p = from + 1; p <= last; p++) p,
    ], page);
    final rows = max(within, current.rows);
    return _join(
      current,
      [...first.items, for (final items in rest) ...items],
      asked: asked,
      rows: rows,
      hasMore: span < maxDays && rows < (current.total ?? rows + 1),
      completeTo: dayAfter(days),
    );
  }

  DateTime dayAfter(int days) {
    final now = _now();
    return DateTime(now.year, now.month, now.day + days);
  }

  /// The library may have changed since [data] was loaded.
  Future<UpcomingData> withLibrary(UpcomingData data) async => UpcomingData(
    works: data.works,
    series: data.series,
    libraryCovers: _library == null
        ? data.libraryCovers
        : await _libraryCovers(_seriesIds(data.works)),
    rows: data.rows,
    total: data.total,
    hasMore: data.hasMore,
    completeTo: data.completeTo,
    loadedAt: data.loadedAt,
  );

  /// The page after the last full one: a part-filled one is asked for again and repeats skipped.
  static int _nextPage(UpcomingData current) => current.rows ~/ pageSize + 1;

  static Set<String> _seriesIds(Iterable<SeriesWork> works) => {
    for (final w in works)
      if (w.seriesId != null) '${w.seriesId}',
  };

  static Future<List<R>> _inGroups<T, R>(
    List<T> items,
    Future<R> Function(T item) run,
  ) async => [
    for (var i = 0; i < items.length; i += _atOnce)
      ...await Future.wait(items.skip(i).take(_atOnce).map(run)),
  ];

  Future<UpcomingData> _join(
    UpcomingData before,
    List<SeriesWork> received, {
    required DateTime asked,
    required int rows,
    required bool hasMore,
    int? total,
    DateTime? completeTo,
  }) async {
    final seen = {for (final w in before.works) w.id};
    final fresh = [
      for (final w in received)
        if (seen.add(w.id)) w,
    ];
    final works = [...before.works, ...fresh];
    final wanted = _seriesIds(works).difference(before.series.keys.toSet());
    final found = await _series(wanted.toList());
    // Last, as a library sync may end while the requests above are out.
    final covers = await _libraryCovers(_seriesIds(works));
    final series = {...before.series, ...found};
    return UpcomingData(
      works: [
        for (final w in works)
          if (_isAllowed(w, series)) w,
      ],
      series: series,
      libraryCovers: covers,
      rows: rows,
      total: total ?? before.total,
      hasMore: hasMore,
      completeTo: completeTo ?? before.completeTo,
      loadedAt: before.loadedAt ?? asked,
    );
  }

  /// Works carry no rating of their own, so the series decides; an unknown series is kept.
  static bool _isAllowed(SeriesWork work, Map<String, UpcomingSeries> series) {
    final allowed = SettingsManager().contentPreferences;
    final rating = series['${work.seriesId}']?.contentRating ?? '';
    return allowed.isEmpty || rating.isEmpty || allowed.contains(rating);
  }

  /// A failed lookup leaves those works without a cover; the next load asks for them again.
  Future<Map<String, UpcomingSeries>> _series(List<String> ids) async {
    final batches = [
      for (var i = 0; i < ids.length; i += pageSize)
        ids.skip(i).take(pageSize).toList(),
    ];
    final found = await _inGroups(batches, (batch) async {
      try {
        return await _home.fetchUpcomingSeries(batch);
      } catch (e, st) {
        _logger.warning('Series lookup for upcoming works failed', e, st);
        return const <UpcomingSeries>[];
      }
    });
    return {
      for (final batch in found)
        for (final s in batch) s.id: s,
    };
  }

  Future<Map<String, String>> _libraryCovers(Set<String> ids) async {
    final library = _library;
    if (library == null || ids.isEmpty || !_auth.isLoggedIn) return const {};
    try {
      return await library.database.libraryEntriesDao.libraryCoversFor(ids);
    } catch (e, st) {
      _logger.warning('Library covers lookup skipped', e, st);
      return const {};
    }
  }
}
