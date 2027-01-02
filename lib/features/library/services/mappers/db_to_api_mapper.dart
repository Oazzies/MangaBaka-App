import 'dart:convert';
import 'package:mangabaka_app/core/database/database.dart' as db;
import 'package:mangabaka_app/core/utils/json_utils.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart'
    as api;
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/features/series/models/series_titles.dart';

class DbToApiMapper {
  static List<String> _decodeStringArray(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) return decoded.whereType<String>().toList();
    } on FormatException {
      // A corrupt cached column reads as empty.
    }
    return [];
  }

  static Map<String, dynamic>? _decodeJsonObject(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } on FormatException {
      // A corrupt cached column reads as empty.
    }
    return null;
  }

  static List<dynamic> _decodeList(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) return decoded;
    } on FormatException {
      // A corrupt cached column reads as empty.
    }
    return [];
  }

  static DateTime? _fromMs(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  static api.LibraryEntry libraryEntryFromDb(
    db.LibraryEntryWithSeries dbEntry,
  ) {
    return api.LibraryEntry(
      id: dbEntry.libraryEntry.id,
      state: dbEntry.libraryEntry.state,
      note: dbEntry.libraryEntry.note,
      progressChapter: dbEntry.libraryEntry.progressChapter,
      progressVolume: dbEntry.libraryEntry.progressVolume,
      numberOfRereads: dbEntry.libraryEntry.numberOfRereads,
      rating: dbEntry.libraryEntry.rating,
      priority: ReadingPriority.parse(dbEntry.libraryEntry.priority),
      createdAt: _fromMs(dbEntry.libraryEntry.createdAtMs),
      updatedAt: _fromMs(dbEntry.libraryEntry.updatedAtMs),
      series: seriesFromDb(dbEntry.series),
    );
  }

  /// The library stream re-emits every row on any change; an unchanged row (Drift compares by
  /// value) reuses its mapping instead of decoding ~10 JSON columns on the UI isolate.
  static final Map<String, (db.SeriesTableData, api.Series)> _seriesCache = {};

  static const int _seriesCacheLimit = 20000;

  static api.Series seriesFromDb(db.SeriesTableData dbSeries) {
    final cached = _seriesCache[dbSeries.id];
    if (cached != null && cached.$1 == dbSeries) {
      final series = cached.$2;
      _rememberTitles(dbSeries, series.secondaryTitles);
      return series;
    }
    final series = _mapSeries(dbSeries);
    if (_seriesCache.length >= _seriesCacheLimit) _seriesCache.clear();
    _seriesCache[dbSeries.id] = (dbSeries, series);
    return series;
  }

  /// Stored rows hold canonical titles; remembering them keeps a later v2 payload in agreement.
  static void _rememberTitles(
    db.SeriesTableData dbSeries,
    List<String> secondaryTitles,
  ) {
    if (SeriesTitles.lookup(dbSeries.id)?.main != dbSeries.title) {
      SeriesTitles.remember(
        dbSeries.id,
        SeriesTitles.stored(
          main: dbSeries.title,
          native: dbSeries.nativeTitle ?? '',
          romanized: dbSeries.romanizedTitle ?? '',
          secondary: secondaryTitles,
        ),
      );
    }
  }

  static api.Series _mapSeries(db.SeriesTableData dbSeries) {
    final source = _decodeJsonObject(dbSeries.source);

    String rating = dbSeries.rating ?? '';
    if (source != null && source.isNotEmpty) {
      final normalizedRatings = source.values
          .map(JsonUtils.normalizedRating)
          .whereType<double>()
          .toList();
      if (normalizedRatings.isNotEmpty) {
        final avg =
            normalizedRatings.reduce((a, b) => a + b) /
            normalizedRatings.length;
        rating = avg.toStringAsFixed(1);
      }
    }

    final secondaryTitles = _decodeStringArray(dbSeries.secondaryTitles);
    _rememberTitles(dbSeries, secondaryTitles);

    return api.Series(
      id: dbSeries.id,
      state: dbSeries.state ?? '',
      mergedWith: dbSeries.mergedWith,
      title: dbSeries.title,
      nativeTitle: dbSeries.nativeTitle ?? '',
      romanizedTitle: dbSeries.romanizedTitle ?? '',
      secondaryTitles: secondaryTitles,
      coverUrl: dbSeries.coverUrl,
      rawCoverUrl: dbSeries.coverUrl,
      authors: _decodeStringArray(dbSeries.authors),
      artists: _decodeStringArray(dbSeries.artists),
      description: dbSeries.description,
      year: dbSeries.year ?? '',
      published: _decodeJsonObject(dbSeries.published),
      status: dbSeries.status ?? '',
      isLicensed: dbSeries.isLicensed ?? '',
      hasAnime: dbSeries.hasAnime ?? '',
      anime: _decodeJsonObject(dbSeries.anime),
      contentRating: dbSeries.contentRating ?? '',
      type: dbSeries.type ?? '',
      rating: rating,
      finalVolume: dbSeries.finalVolume ?? '',
      totalChapters: dbSeries.totalChapters ?? '',
      links: _decodeList(dbSeries.links),
      publishers: _decodeStringArray(dbSeries.publishers),
      genres: _decodeStringArray(dbSeries.genres),
      tags: _decodeStringArray(dbSeries.tags),
      lastUpdated: dbSeries.lastUpdated ?? '',
      relationships: _decodeJsonObject(dbSeries.relationships),
      source: source,
    );
  }
}
