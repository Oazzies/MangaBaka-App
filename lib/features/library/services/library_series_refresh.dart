import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Re-fetches the series behind library entries, one slice a run, so chapter
/// counts, status and covers don't stay at what the first download saw.
///
/// The change feed carries no series data, and a sync only fetches series for
/// entries that changed. Slices go in series id order, so the batch URLs repeat
/// and a CDN hit costs nothing against the rate limit.
class LibrarySeriesRefresh {
  LibrarySeriesRefresh({
    required this.database,
    required this.fetchSeries,
    this.sliceSize = 250,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The catalog caches a series for up to 7 days, so running more often gains little.
  static const Duration interval = Duration(hours: 6);
  static const String afterKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_after';
  static const String ranAtKey =
      '${AppConstants.prefixStorageKey}library_series_refresh_at';

  final AppDatabase database;
  final Future<List<Series>> Function(List<String> ids) fetchSeries;
  final int sliceSize;
  final DateTime Function() _now;

  /// [justFetchedAll] marks a sync that fetched every series: it only starts the interval.
  Future<void> run({
    bool justFetchedAll = false,
    bool Function()? isStale,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = _now().toUtc();
    if (justFetchedAll) {
      await prefs.setString(ranAtKey, now.toIso8601String());
      return;
    }
    final ranAt = DateTime.tryParse(prefs.getString(ranAtKey) ?? '');
    if (ranAt != null && now.difference(ranAt) < interval) return;

    final ids = await _nextSlice(prefs.getString(afterKey));
    if (ids.isEmpty) return;
    final series = await fetchSeries(ids);
    if (isStale?.call() ?? false) return;

    await database.seriesDao.upsertSeries(series);
    await prefs.setString(afterKey, ids.last);
    await prefs.setString(ranAtKey, now.toIso8601String());
  }

  Future<List<String>> _nextSlice(String? after) async {
    final ahead = await _seriesIds(after: after, limit: sliceSize);
    if (after == null || ahead.length == sliceSize) return ahead;
    final fromStart = await _seriesIds(limit: sliceSize - ahead.length);
    return [...ahead, ...fromStart.where((id) => !ahead.contains(id))];
  }

  Future<List<String>> _seriesIds({String? after, required int limit}) async {
    final t = database.libraryEntriesTable;
    final query = database.selectOnly(t, distinct: true)
      ..addColumns([t.seriesId])
      ..orderBy([OrderingTerm.asc(t.seriesId)])
      ..limit(limit);
    if (after != null) query.where(t.seriesId.isBiggerThanValue(after));
    return [for (final row in await query.get()) row.read(t.seriesId)!];
  }
}
