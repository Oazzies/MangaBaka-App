import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_results_controller.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

import '../../support/fixtures.dart';

class _FakeSearch extends Fake implements SeriesSearchService {
  final pages = <int>[];
  final seeds = <Object?>[];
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
    seeds.add(extraParams['random_seed']);
    if (fail) throw Exception('offline');
    return SeriesSearchResult(
      series: [
        for (var i = 0; i < kept; i++)
          Series.fromSimilarJson(Fixtures.seriesJson(page * 100 + i)),
      ],
      total: 0,
      receivedCount: AppConstants.defaultPageLimit,
    );
  }
}

void main() {
  late _FakeSearch search;

  BrowseResultsController make({String sortBy = 'score_desc'}) =>
      BrowseResultsController(
        search: search,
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
}
