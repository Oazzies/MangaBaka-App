import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show DateUtils;
import 'package:mangabaka_app/core/database/app_data_location.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:path/path.dart' as p;

/// Every volume due in the coming two months, asked for once a day and kept on the device.
class ReleaseFeed {
  static final _logger = LoggingService.logger;

  static const int days = 60;

  /// The API drops a day once it has passed. A volume must stay known until its other edition,
  /// often weeks later, is out as well.
  static const int keptDays = 90;

  static const int _pageSize = 50;
  static const int _maxPages = 60;
  static const String _fileName = 'release_feed.json';

  final HomeService _home;
  final Future<File> Function() _file;
  final DateTime Function() _now;

  List<SeriesWork> _works = const [];
  DateTime? _loadedAt;
  Future<void>? _restored;

  ReleaseFeed({
    required HomeService home,
    Future<File> Function()? file,
    DateTime Function()? now,
  }) : _home = home,
       _file = file ?? _defaultFile,
       _now = now ?? DateTime.now;

  static Future<File> _defaultFile() async {
    final folder = await AppDataLocation.directoryFor(const [_fileName]);
    return File(p.join(folder.path, _fileName));
  }

  void dispose() => _home.dispose();

  /// What the device holds, without asking the API.
  Future<List<SeriesWork>> stored() async {
    await (_restored ??= _restore());
    return _works;
  }

  /// Today's copy; the last one when the API cannot be reached, or once [isWanted] says no.
  Future<List<SeriesWork>> latest({bool Function()? isWanted}) async {
    await stored();
    final now = _now();
    if (_loadedAt case final at? when DateUtils.isSameDay(at, now)) {
      return _works;
    }
    try {
      final received = await _download(isWanted);
      if (received == null) return _works;
      _works = _withPassed(received, now);
      _loadedAt = now;
      await _save();
    } catch (e, st) {
      _logger.warning('Release feed not refreshed', e, st);
    }
    return _works;
  }

  /// One page at a time: the request budget is shared with the screen that is loading.
  Future<List<SeriesWork>?> _download(bool Function()? isWanted) async {
    final works = <SeriesWork>[];
    for (var page = 1; page <= _maxPages; page++) {
      final received = await _home.fetchUpcomingPage(
        page,
        limit: _pageSize,
        // One more, for a server whose day started before the user's.
        days: days + 1,
      );
      works.addAll(received.items);
      if (!received.hasNext) break;
      if (!(isWanted?.call() ?? true)) return null;
    }
    return works;
  }

  /// The API's list starts at its own today, which is a UTC day.
  List<SeriesWork> _withPassed(List<SeriesWork> received, DateTime now) {
    final utc = now.toUtc();
    final start = DateTime(utc.year, utc.month, utc.day);
    final oldest = DateTime(now.year, now.month, now.day - keptDays);
    final ids = {for (final w in received) w.id};
    return [
      for (final w in _works)
        if (UpcomingData.dayOf(w) case final day?
            when day.isBefore(start) && !day.isBefore(oldest))
          if (!ids.contains(w.id)) w,
      ...received,
    ];
  }

  Future<void> _restore() async {
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final json = jsonDecode(await file.readAsString());
      if (json case {
        'loaded_at': final String loadedAt,
        'works': final List works,
      }) {
        _works = [for (final w in works.whereType<Map>()) _decode(w)];
        _loadedAt = DateTime.tryParse(loadedAt);
      }
    } catch (e, st) {
      _logger.warning('Stored release feed unreadable', e, st);
    }
  }

  /// Written beside the old copy first, so a stopped app leaves one of the two whole.
  Future<void> _save() async {
    try {
      final file = await _file();
      final draft = File('${file.path}.new');
      await draft.writeAsString(
        jsonEncode({
          'loaded_at': _loadedAt?.toIso8601String(),
          'works': [for (final w in _works) _encode(w)],
        }),
      );
      await draft.rename(file.path);
    } catch (e, st) {
      _logger.warning('Release feed not stored', e, st);
    }
  }

  static Map<String, Object?> _encode(SeriesWork w) => {
    'id': w.id,
    'series': w.seriesId,
    'title': w.seriesTitle,
    'day': w.releaseDate,
    'volume': w.sequenceString,
    'medium': w.medium,
    'edition': w.edition,
    'publisher': w.publisher,
    'price': w.priceString,
    'image': w.imageUrl,
  };

  static SeriesWork _decode(Map<dynamic, dynamic> json) => SeriesWork(
    id: json['id'] as String,
    seriesId: json['series'] as int?,
    seriesTitle: json['title'] as String?,
    subTitle: '',
    countType: '',
    releaseDate: json['day'] as String,
    sequenceString: json['volume'] as String,
    pages: 0,
    medium: json['medium'] as String,
    edition: json['edition'] as String,
    publisher: json['publisher'] as String,
    priceString: json['price'] as String?,
    imageUrl: json['image'] as String?,
  );
}
