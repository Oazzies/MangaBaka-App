import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_results_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

import '../../support/fixtures.dart';

class _FakeSearch extends Fake implements SeriesSearchService {
  final pages = <int>[];
  final seeds = <Object?>[];
  final texts = <String>[];
  final sorts = <String?>[];
  final params = <Map<String, dynamic>>[];
  bool fail = false;
  int kept = AppConstants.defaultPageLimit;

  @override
  Future<SeriesSearchResult> searchSeries(
    String query, {
    String? sortBy,
    String? type,
    Map<String, dynamic>? extraParams,
  }) async {
    final page = extraParams!['page'] as int;
    pages.add(page);
    texts.add(query);
    sorts.add(sortBy);
    params.add(extraParams);
    seeds.add(extraParams['random_seed']);
    if (fail) throw Exception('offline');
    return SeriesSearchResult(
      series: [
        for (var i = 0; i < kept; i++)
          Series.fromSimilarJson(Fixtures.seriesJson(page * 100 + i)),
      ],
      total: 999,
      receivedCount: AppConstants.defaultPageLimit,
    );
  }
}

void main() {
  late _FakeSearch search;

  BrowseResultsController make({String sortBy = 'score_desc'}) =>
      BrowseResultsController(
        source: search.searchSeries,
        excludeUserId: () => null,
        query: BrowseResultsQuery(
          sortBy: sortBy,
          randomSeed: sortBy == 'random' ? 0.25 : null,
        ),
      );

  setUp(() => search = _FakeSearch());

  test('a page shortened by local filtering still has more', () async {
    search.kept = 5;
    final c = make();
    await c.reload();

    expect(c.results, hasLength(5));
    expect(c.hasMore, isTrue);
    c.dispose();
  });

  test('a failed later page keeps the results and retries that page', () async {
    final c = make();
    await c.reload();
    search.fail = true;
    await c.loadMore();

    expect(c.loadMoreFailed, isTrue);
    expect(c.errorKey, isNull);
    expect(c.results, hasLength(AppConstants.defaultPageLimit));

    await c.loadMore();
    expect(search.pages, [1, 2], reason: 'no automatic retry after a failure');

    search.fail = false;
    await c.retryLoadMore();
    expect(search.pages.last, 2);
    expect(c.results, hasLength(AppConstants.defaultPageLimit * 2));
    c.dispose();
  });

  test('reload starts again from the first page', () async {
    final c = make();
    await c.reload();
    await c.loadMore();
    await c.reload();

    expect(search.pages.last, 1);
    expect(c.results, hasLength(AppConstants.defaultPageLimit));
    c.dispose();
  });

  test('random pages forward under one seed', () async {
    final c = make(sortBy: 'random');
    await c.reload();
    await c.loadMore();

    expect(search.pages, [1, 2]);
    expect(search.seeds, [0.25, 0.25]);
    c.dispose();
  });

  test('a reshuffle starts over under a new seed, and pages under that', () async {
    final c = make(sortBy: 'random');
    addTearDown(c.dispose);
    await c.reload();
    await c.loadMore();
    await c.reshuffle();
    await c.loadMore();
    expect(search.pages, [1, 2, 1, 2]);
    expect(search.seeds[2], isNot(search.seeds[0]));
    expect(search.seeds[3], search.seeds[2]);
  });

  test('a random list has no total, also while the next list loads', () async {
    final c = make(sortBy: 'random');
    await c.reload();
    expect(c.total, 0);

    c.setFilters(SearchFilters(sortBy: 'score_desc'));
    expect(c.total, 0);
    await pumpEventQueue();
    expect(c.total, 999);
    c.dispose();
  });

  test('only a list in random order can be shuffled', () async {
    final c = make(sortBy: 'random');
    addTearDown(c.dispose);
    await c.reload();
    expect(c.isRandom, isTrue);
    c.submitText('isekai');
    expect(c.isRandom, isFalse);
    c.submitText('');
    c.setFilters(SearchFilters(sortBy: 'score_desc'));
    expect(c.isRandom, isFalse);
  });

  test('what makes the section is on every page, a filter replaces it', () async {
    final c = BrowseResultsController(
      source: search.searchSeries,
      excludeUserId: () => null,
      query: const BrowseResultsQuery(
        sortBy: 'published_start_date_desc',
        params: {'rating_lower': 1, 'published_start_date_lower': '2026-01-01'},
      ),
    );
    await c.reload();
    await c.loadMore();
    expect(search.params.map((p) => p['published_start_date_lower']), [
      '2026-01-01',
      '2026-01-01',
    ]);
    expect(search.pages, [1, 2]);

    c.setFilters(SearchFilters(ratingLower: 80));
    await pumpEventQueue();
    expect(search.params.last['rating_lower'], 80);
    expect(search.params.last['published_start_date_lower'], '2026-01-01');
    c.dispose();
  });

  group('searching a section', () {
    BrowseResultsController tagged() => BrowseResultsController(
      source: search.searchSeries,
      excludeUserId: () => null,
      query: const BrowseResultsQuery(
        sortBy: 'score_desc',
        type: 'manga',
        tagId: '5',
      ),
    );

    test('text keeps the section and drops the sort', () async {
      final c = tagged();
      await c.reload();
      c.submitText(' isekai ');
      await pumpEventQueue();

      expect(search.texts, ['', 'isekai']);
      expect(search.sorts, ['score_desc', null]);
      expect(search.params.last['tag'], '5');
      expect(search.pages, [1, 1]);
      c.dispose();
    });

    test('filters add to the section; a type or sort replaces its own', () async {
      final c = tagged();
      c.setFilters(
        SearchFilters(
          type: const ['novel'],
          tag: const ['9'],
          tagMode: 'or',
          sortBy: 'popularity_asc',
        ),
      );
      await pumpEventQueue();

      expect(search.params.last['tag'], ['5', '9']);
      expect(search.params.last.containsKey('tag_mode'), isFalse);
      expect(search.params.last['type'], ['novel']);
      expect(search.sorts.last, 'popularity_asc');
      c.dispose();
    });

    for (final own in const [
      BrowseResultsQuery(sortBy: 'score_desc', publisher: 'Viz'),
      BrowseResultsQuery(sortBy: 'score_desc', publisherId: '35'),
    ]) {
      final byId = own.publisherId != null;
      test('a publisher filter never leaves the publisher'
          '${byId ? ', known by id' : ''}', () async {
        final c = BrowseResultsController(
          source: search.searchSeries,
          excludeUserId: () => null,
          query: own,
        );
        c.setFilters(SearchFilters(publisher: const ['Yen Press']));
        await pumpEventQueue();
        expect(search.params.last['publisher'], own.publisher);
        expect(search.params.last['publisher_id'], own.publisherId);
        c.dispose();
      });
    }

    test('a picked Random sort pages under one seed', () async {
      final c = tagged();
      c.setFilters(SearchFilters(sortBy: 'random'));
      await pumpEventQueue();
      await c.loadMore();
      expect(search.pages, [1, 2]);
      expect(search.seeds.first, isNotNull);
      expect(search.seeds.toSet(), hasLength(1));
      c.dispose();
    });

    test('leaving search loads the plain section again, once', () async {
      final c = tagged();
      await c.reload();
      c.clearSearch();
      expect(search.pages, hasLength(1), reason: 'nothing was narrowed');

      c.submitText('isekai');
      await pumpEventQueue();
      expect(c.results, isNotEmpty);
      c.clearSearch();
      expect(c.isReplacing, isTrue);
      expect(c.results, isNotEmpty, reason: 'old results stay while loading');
      await pumpEventQueue();
      expect(search.texts.last, '');
      expect(c.isReplacing, isFalse);
      c.dispose();
    });
  });
}
