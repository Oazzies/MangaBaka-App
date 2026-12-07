import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Re-fetches the series behind library entries, one slice a run, so chapter
/// counts, status and covers don't stay at what the first download saw.
///
/// The change feed carries no series data, and a sync only fetches series for
/// entries that changed. Ongoing series, whose chapter totals and unread counts
/// move, get most of each slice; finished ones get [finishedShare] of it. Each
/// side goes round in series id order, so the batch URLs repeat and a CDN hit
/// costs nothing against the rate limit.
class LibrarySeriesRefresh {
  LibrarySeriesRefresh({
    required this.database,
    required this.fetchSeries,
    this.sliceSize = 250,
    DateTime Function()? now,
    Logger? logger,
  }) : _now = now ?? DateTime.now,
       _logger = logger ?? LoggingService.logger;

  /// The catalog caches a series for up to 7 days, so running more often gains little.
  static const Duration interval = Duration(hours: 6);

  /// At most this part of a slice goes to finished series; what they leave goes to ongoing ones.
  static const double finishedShare = 0.2;

  static const String ongoingAfterKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_after_ongoing';
  static const String finishedAfterKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_after_finished';
  static const String ranAtKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_at';
  static const String retryKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_retry';
  static const List<String> keys = [
    retryKey,
    ongoingAfterKey,
    finishedAfterKey,
    ranAtKey,
  ];

  /// Series with these statuses won't gain chapters.
  static const List<String> _finished = ['completed', 'cancelled'];

  /// Merged and deleted series keep their data as it was; the batch leaves
  /// them out, so each would cost a request of its own.
  static const List<String> _settled = ['merged', 'deleted'];

  /// Queues [ids] for the next run to fetch first, such as stored series a
  /// sync could not fetch again.
  static Future<void> retryFirst(
    SharedPreferences prefs,
    Iterable<String> ids,
  ) async {
    if (ids.isEmpty) return;
    final queued = prefs.getStringList(retryKey) ?? const <String>[];
    await prefs.setStringList(retryKey, {...queued, ...ids}.toList());
  }

  static Future<void> reset(SharedPreferences prefs) async {
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  final AppDatabase database;
  final Future<SeriesLookup> Function(List<String> ids, bool Function() isStale)
  fetchSeries;
  final int sliceSize;
  final DateTime Function() _now;
  final Logger _logger;

  /// Best effort, so it never throws. [justFetchedAll] marks a sync that fetched
  /// every series: it only starts the interval.
  Future<void> run({
    bool justFetchedAll = false,
    bool Function()? isStale,
  }) async {
    try {
      await _run(justFetchedAll, isStale);
    } catch (e) {
      _logger.warning('Refreshing library series failed: $e');
    }
  }

  Future<void> _run(bool justFetchedAll, bool Function()? isStale) async {
    bool stale() => isStale?.call() ?? false;
    final prefs = await SharedPreferences.getInstance();
    // A sign-out resets these keys; a run it outdated must not write them back.
    Future<void> save(String key, String value) async {
      if (!stale()) await prefs.setString(key, value);
    }

    final now = _now().toUtc();
    if (justFetchedAll) return save(ranAtKey, now.toIso8601String());
    final ranAt = DateTime.tryParse(prefs.getString(ranAtKey) ?? '');
    // A time ahead of now came from a clock that was wrong; it doesn't count.
    final waiting =
        ranAt != null &&
        !ranAt.isAfter(now) &&
        now.difference(ranAt) < interval;
    if (stale() || waiting) return;

    final queued = prefs.getStringList(retryKey) ?? const <String>[];
    final retry = queued.take(sliceSize).toList();
    final room = sliceSize - retry.length;
    final finishedLimit = (room * finishedShare).floor();
    final finishedReserved = finishedLimit == 0
        ? 0
        : (await _seriesIds(finished: true, limit: finishedLimit)).length;
    final ongoing = await _nextSlice(
      prefs.getString(ongoingAfterKey),
      room - finishedReserved,
      finished: false,
    );
    final finished = await _nextSlice(
      prefs.getString(finishedAfterKey),
      room - ongoing.length,
      finished: true,
    );
    final ids = {...retry, ...ongoing, ...finished}.toList();
    if (ids.isEmpty || stale()) return;
    final lookup = await fetchSeries(ids, stale);
    if (stale()) return;

    await database.seriesDao.upsertSeries(lookup.series);
    if (!stale()) {
      await prefs.setStringList(
        retryKey,
        {...queued.skip(retry.length), ...lookup.failed}.toList(),
      );
    }
    if (ongoing.isNotEmpty) await save(ongoingAfterKey, ongoing.last);
    if (finished.isNotEmpty) await save(finishedAfterKey, finished.last);
    await save(ranAtKey, now.toIso8601String());
  }

  Future<List<String>> _nextSlice(
    String? after,
    int limit, {
    required bool finished,
  }) async {
    if (limit <= 0) return const [];
    final ahead = await _seriesIds(
      finished: finished,
      after: after,
      limit: limit,
    );
    if (after == null || ahead.length == limit) return ahead;
    final fromStart = await _seriesIds(
      finished: finished,
      limit: limit - ahead.length,
    );
    return [...ahead, ...fromStart.where((id) => !ahead.contains(id))];
  }

  Future<List<String>> _seriesIds({
    required bool finished,
    String? after,
    required int limit,
  }) async {
    final e = database.libraryEntriesTable;
    final s = database.seriesTable;
    final query = database.selectOnly(e, distinct: true)
      ..join([innerJoin(s, s.id.equalsExp(e.seriesId))])
      ..addColumns([e.seriesId])
      ..where(
        finished
            ? s.status.isIn(_finished)
            : s.status.isNotIn(_finished) | s.status.isNull(),
      )
      ..where(s.state.isNotIn(_settled) | s.state.isNull())
      ..orderBy([OrderingTerm.asc(e.seriesId)])
      ..limit(limit);
    if (after != null) query.where(e.seriesId.isBiggerThanValue(after));
    return [for (final row in await query.get()) row.read(e.seriesId)!];
  }
}
