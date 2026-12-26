import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';
import 'package:mangabaka_app/features/transfer/services/series_matcher.dart';

Series series(
  int id,
  String title, {
  String type = 'manga',
  String state = 'active',
  int? mergedWith,
  List<String> also = const [],
  Map<String, Object?>? source,
}) => Series.fromJson({
  'id': id,
  'title': title,
  'type': type,
  'state': state,
  'merged_with': mergedWith,
  'secondary_titles': {
    'en': [
      for (final t in also) {'type': 'alternative', 'title': t},
    ],
  },
  'source': source,
});

void main() {
  final catalog = <String, Series>{};
  final sources = <(TrackerSite, String), Series>{};
  final titles = <String, List<Series>>{};
  final asked = <String>[];
  Object? failure;

  setUp(() {
    catalog.clear();
    sources.clear();
    titles.clear();
    asked.clear();
    failure = null;
  });

  Future<Map<int, SeriesMatch>> match(
    List<ImportEntry> entries, {
    Map<int, Series> known = const {},
    bool allowNovels = true,
    bool Function()? isStale,
  }) async {
    final out = <int, SeriesMatch>{};
    await SeriesMatcher(
      byId: (ids) async {
        asked.add('ids ${ids.length}');
        if (failure case final error?) throw error;
        return SeriesLookup([for (final id in ids) ?catalog[id]]);
      },
      bySource: (site, id) async {
        asked.add('${site.name} $id');
        if (failure case final error?) throw error;
        return [?sources[(site, id)]];
      },
      byTitle: (title) async {
        asked.add(title);
        if (failure case final error?) throw error;
        return titles[title] ?? const [];
      },
      known: known,
    ).run(
      entries,
      onMatch: (i, m) => out[i] = m,
      allowNovels: allowNovels,
      isStale: isStale,
    );
    return out;
  }

  test('a series already in the library needs no request', () async {
    final own = series(
      7,
      'Mine',
      source: {
        'my_anime_list': {'id': 2},
        'anime_planet': {'id': 'mine'},
      },
    );
    final out = await match(
      [
        const ImportEntry('a', seriesId: 7),
        const ImportEntry('b', ids: {TrackerSite.myAnimeList: '2'}),
        const ImportEntry('c', ids: {TrackerSite.animePlanet: 'Mine'}),
      ],
      known: {7: own},
    );
    expect([for (final m in out.values) m.series!.id], ['7', '7', '7']);
    expect(asked, isEmpty);
  });

  test('MangaBaka ids go fifty at a time and follow a merge', () async {
    for (var id = 1; id <= 60; id++) {
      catalog['$id'] = series(id, 'S$id');
    }
    catalog['3'] = series(3, 'Old', state: 'merged', mergedWith: 90);
    catalog['90'] = series(90, 'New');
    final out = await match([
      for (var id = 1; id <= 60; id++) ImportEntry('', seriesId: id),
    ]);
    expect(out, hasLength(60));
    expect(out[2]!.series!.id, '90');
    expect(asked, ['ids 50', 'ids 1', 'ids 10']);
  });

  test('a deleted id falls back to the tracker ids', () async {
    catalog['3'] = series(3, 'Gone', state: 'deleted');
    sources[(TrackerSite.aniList, '10')] = series(4, 'Found');
    final out = await match([
      const ImportEntry('x', seriesId: 3, ids: {TrackerSite.aniList: '10'}),
    ]);
    expect(out[0]!.series!.id, '4');
  });

  test('tries every tracker id before the title', () async {
    sources[(TrackerSite.mangaUpdates, 'abc')] = series(4, 'Found');
    final out = await match([
      const ImportEntry(
        'x',
        ids: {TrackerSite.aniList: '1', TrackerSite.mangaUpdates: 'abc'},
      ),
    ]);
    expect(out[0]!.status, MatchStatus.found);
    expect(asked, ['aniList 1', 'mangaUpdates abc']);
  });

  test('a title that fits an unknown id is asked about', () async {
    titles['Solo'] = [series(1, 'Solo')];
    final out = await match([
      const ImportEntry('Solo', ids: {TrackerSite.aniList: '1'}),
      const ImportEntry('Solo'),
    ]);
    expect(out[0]!.status, MatchStatus.choose);
    expect(out[1]!.status, MatchStatus.found);
  });

  test('the same title is looked up once', () async {
    titles['Solo'] = [series(1, 'Solo')];
    await match(const [ImportEntry('Solo'), ImportEntry('Solo')]);
    expect(asked, ['Solo']);
  });

  test('gives up once the connection is gone, and says which failed', () async {
    failure = NetworkException(message: 'gone');
    final out = await match([for (var i = 0; i < 40; i++) ImportEntry('T$i')]);
    expect(out, hasLength(40));
    expect({for (final m in out.values) m.status}, {MatchStatus.failed});
    expect(asked.length, lessThan(10));
  });

  test('stops when nobody is waiting any more', () async {
    var checks = 0;
    final out = await match([
      for (var i = 0; i < 40; i++) ImportEntry('T$i'),
    ], isStale: () => ++checks > 8);
    expect(out.length, lessThan(12));
  });

  group('by title', () {
    SeriesMatch pick(
      String title,
      List<Series> of, {
      bool allowNovels = true,
    }) => SeriesMatcher.pick(title, of, allowNovels: allowNovels);

    test('case and punctuation do not matter', () {
      final m = pick('one-punch man', [series(1, 'ONE PUNCH-MAN')]);
      expect(m.series!.id, '1');
    });

    test('the comic wins from the novel of the same name', () {
      final m = pick('Diaries', [
        series(2, 'Diaries', type: 'novel'),
        series(1, 'Diaries'),
        series(3, 'Diaries: Art Book', type: 'other'),
      ]);
      expect(m.series!.id, '1');
      expect([for (final s in m.candidates) s.id], ['1', '2', '3']);
    });

    test('a main title wins from a nickname', () {
      final m = pick('One Piece', [
        series(2, 'Wan', also: ['One Piece']),
        series(1, 'ONE PIECE'),
      ]);
      expect(m.series!.id, '1');
    });

    test('two of the same name are a question', () {
      final m = pick('Monster', [series(1, 'Monster'), series(2, 'MONSTER')]);
      expect(m.status, MatchStatus.choose);
      expect(m.candidates, hasLength(2));
    });

    test('something close is a suggestion, not a match', () {
      final m = pick('Titan', [series(1, 'Attack on Titan')]);
      expect(m.status, MatchStatus.choose);
    });

    test('a comic app never matches a novel', () {
      final m = pick('Diaries', [
        series(2, 'Diaries', type: 'novel'),
      ], allowNovels: false);
      expect(m.status, MatchStatus.notFound);
    });

    test('titles without letters still compare', () {
      final m = pick('+ +', [series(1, '++'), series(2, '+ +')]);
      expect(m.series!.id, '2');
    });
  });
}
