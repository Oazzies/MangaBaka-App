part of 'statistics_service.dart';

extension _StatisticsHighlights on StatisticsService {
  /// Counted by name: the local database stores publisher names only, not ids.
  Future<List<PublisherCount>> _topPublishers(
    List<String>? contentPreferences, {
    int limit = 8,
  }) async {
    final query = _whereRated(
      _db.selectOnly(_db.libraryEntriesTable).join([_seriesJoin()])
        ..addColumns([_db.seriesTable.publishers]),
      contentPreferences,
    );

    final counts = <String, int>{};
    for (final row in await query.get()) {
      final raw = row.read(_db.seriesTable.publishers);
      if (raw == null || raw.isEmpty) continue;
      final Object? decoded;
      try {
        decoded = json.decode(raw);
      } on FormatException {
        continue;
      }
      if (decoded is! List) continue;
      // A publisher listed twice on one series (two regional editions) counts once.
      for (final name in {for (final p in decoded) p.toString()}) {
        if (name.isNotEmpty) counts[name] = (counts[name] ?? 0) + 1;
      }
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return [
      for (final e in sorted.take(limit)) (name: e.key, count: e.value),
    ];
  }

  Future<LibraryEntryWithSeries?> _topEntry(
    List<String>? contentPreferences,
    drift.Expression<int> rankBy, {
    bool positiveOnly = false,
  }) async {
    final query = _whereRated(
      _db.select(_db.libraryEntriesTable).join([_seriesJoin()])
        ..where(
          positiveOnly
              ? rankBy.isBiggerThanValue(0)
              : rankBy.isNotNull(),
        ),
      contentPreferences,
    );
    query
      ..orderBy([
        drift.OrderingTerm.desc(rankBy),
        drift.OrderingTerm.asc(_db.seriesTable.title),
      ])
      ..limit(1);

    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return LibraryEntryWithSeries(
      libraryEntry: row.readTable(_db.libraryEntriesTable),
      series: row.readTable(_db.seriesTable),
    );
  }
}
