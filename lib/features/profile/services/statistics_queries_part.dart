part of 'statistics_service.dart';

extension _StatisticsHighlights on StatisticsService {
  static const int _topCount = 8;

  Future<({List<NameCount> publishers, List<NameCount> genres, List<int> scores})>
  _breakdown(List<String>? contentPreferences) async {
    final query = _whereRated(
      _db.selectOnly(_db.libraryEntriesTable).join([_seriesJoin()])
        ..addColumns([
          _db.seriesTable.publishers,
          _db.seriesTable.genres,
          _db.libraryEntriesTable.rating,
        ]),
      contentPreferences,
    );

    // Counted by name: the local database stores publisher names only, not ids.
    final publishers = <String, int>{};
    final genres = <String, int>{};
    final scores = List<int>.filled(10, 0);
    for (final row in await query.get()) {
      _tally(publishers, row.read(_db.seriesTable.publishers));
      _tally(genres, row.read(_db.seriesTable.genres));
      final rating = row.read(_db.libraryEntriesTable.rating) ?? 0;
      if (rating > 0) scores[((rating - 1) ~/ 10).clamp(0, 9)]++;
    }
    return (
      publishers: _top(publishers),
      genres: _top(genres),
      scores: scores.every((n) => n == 0) ? const <int>[] : scores,
    );
  }

  static void _tally(Map<String, int> counts, String? raw) {
    if (raw == null || raw.isEmpty) return;
    final Object? decoded;
    try {
      decoded = json.decode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! List) return;
    // A publisher listed twice on one series (two regional editions) counts once.
    for (final name in {for (final n in decoded) n.toString()}) {
      if (name.isNotEmpty) counts[name] = (counts[name] ?? 0) + 1;
    }
  }

  static List<NameCount> _top(Map<String, int> counts) {
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return [
      for (final e in sorted.take(_topCount)) (name: e.key, count: e.value),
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
