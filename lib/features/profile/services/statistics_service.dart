import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

part 'statistics_queries_part.dart';

typedef LibraryTotals = ({
  int totalSeries,
  int chaptersRead,
  int volumesRead,
  int totalRereads,
  double meanScore,
  double completionRate,
  double finishRate,
});

typedef NameCount = ({String name, int count});

typedef LibraryStatistics = ({
  LibraryTotals totals,
  LibraryEntryWithSeries? highestRated,
  LibraryEntryWithSeries? mostReread,
  List<NameCount> topPublishers,
  List<NameCount> topGenres,

  /// Ten steps of ten points, 1–10 first. Empty when nothing is rated.
  List<int> scoreSpread,
});

class StatisticsService {
  static const LibraryTotals emptyTotals = (
    totalSeries: 0,
    chaptersRead: 0,
    volumesRead: 0,
    totalRereads: 0,
    meanScore: 0.0,
    completionRate: 0.0,
    finishRate: 0.0,
  );

  static const LibraryStatistics empty = (
    totals: emptyTotals,
    highestRated: null,
    mostReread: null,
    topPublishers: <NameCount>[],
    topGenres: <NameCount>[],
    scoreSpread: <int>[],
  );

  final _logger = LoggingService.logger;
  final AppDatabase _db;

  StatisticsService(this._db);

  /// Without [highlights], only the single aggregate query runs.
  Future<LibraryStatistics> getStatistics({
    List<String>? contentPreferences,
    bool highlights = true,
  }) async {
    try {
      final totals = await _totals(contentPreferences);
      if (!highlights) {
        return (
          totals: totals,
          highestRated: null,
          mostReread: null,
          topPublishers: const <NameCount>[],
          topGenres: const <NameCount>[],
          scoreSpread: const <int>[],
        );
      }
      final breakdown = await _breakdown(contentPreferences);
      return (
        totals: totals,
        highestRated: await _topEntry(
          contentPreferences,
          _db.libraryEntriesTable.rating,
        ),
        mostReread: await _topEntry(
          contentPreferences,
          _db.libraryEntriesTable.numberOfRereads,
          positiveOnly: true,
        ),
        topPublishers: breakdown.publishers,
        topGenres: breakdown.genres,
        scoreSpread: breakdown.scores,
      );
    } catch (e, st) {
      _logger.severe('Failed to read library statistics', e, st);
      throw DatabaseException(
        message: 'Failed to read library statistics',
        originalError: e,
        stackTrace: st,
      );
    }
  }

  Future<LibraryTotals> _totals(List<String>? contentPreferences) async {
    final entries = _db.libraryEntriesTable;
    final total = drift.countAll();
    final chapters = entries.progressChapter.sum();
    final volumes = entries.progressVolume.sum();
    final rereads = entries.numberOfRereads.sum();
    final mean = entries.rating.avg();
    final completed = drift.countAll(
      filter: entries.state.equals('completed'),
    );
    final dropped = drift.countAll(filter: entries.state.equals('dropped'));

    final query = _whereRated(
      _db.selectOnly(entries).join([_seriesJoin()])
        ..addColumns([
          total,
          chapters,
          volumes,
          rereads,
          mean,
          completed,
          dropped,
        ]),
      contentPreferences,
    );
    final row = await query.getSingle();

    final count = row.read(total) ?? 0;
    final done = row.read(completed) ?? 0;
    final quit = row.read(dropped) ?? 0;
    return (
      totalSeries: count,
      chaptersRead: row.read(chapters) ?? 0,
      volumesRead: row.read(volumes) ?? 0,
      totalRereads: row.read(rereads) ?? 0,
      meanScore: row.read(mean) ?? 0.0,
      completionRate: count == 0 ? 0.0 : done / count * 100,
      finishRate: done + quit == 0 ? 0.0 : done / (done + quit) * 100,
    );
  }

  drift.Join _seriesJoin() => drift.innerJoin(
    _db.seriesTable,
    _db.seriesTable.id.equalsExp(_db.libraryEntriesTable.seriesId),
  );

  Q _whereRated<Q extends drift.JoinedSelectStatement>(
    Q query,
    List<String>? contentPreferences,
  ) {
    if (contentPreferences != null && contentPreferences.isNotEmpty) {
      query.where(
        _db.seriesTable.contentRating.isIn(
          contentPreferences.map((e) => e.toLowerCase()).toList(),
        ),
      );
    }
    return query;
  }
}
