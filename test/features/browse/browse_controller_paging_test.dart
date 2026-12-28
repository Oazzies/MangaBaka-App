import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/barcode_search.dart';
import 'package:mangabaka_app/features/browse/services/book_lookup_service.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/fixtures.dart';

class _Call {
  final String query;
  final int page;
  final SearchFilters filters;
  _Call(this.query, this.page, this.filters);
}

class _FakeGateway extends Fake implements BrowseSearchGateway {
  final calls = <_Call>[];
  final publisherCalls = <String>[];
  bool fail = false;

  @override
  Future<BrowsePage<Series>> fetchSeries({
    required String query,
    required int page,
    required SearchFilters filters,
    required int alreadyLoaded,
  }) async {
    calls.add(_Call(query, page, filters));
    if (fail) throw Exception('offline');
    final items = [
      for (var i = 0; i < AppConstants.defaultPageLimit; i++)
        Series.fromSimilarJson(Fixtures.seriesJson(page * 100 + i)),
    ];
    return BrowsePage(items: items, total: 999, hasMore: true);
  }

  @override
  Future<BrowsePage<Publisher>> fetchPublishers({
    required String query,
    required int page,
    required int alreadyLoaded,
    String? sortBy,
  }) async {
    publisherCalls.add(query);
    return const BrowsePage(items: [], total: 0, hasMore: false);
  }
}

class _FakeLookup extends Fake implements BookLookupService {
  @override
  Future<String?> lookupTitleByIsbn(String isbn) async => 'Frieren';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeGateway gateway;
  late BrowseController controller;

  setUp(() {
    gateway = _FakeGateway();
    controller = BrowseController(
      gateway: gateway,
      barcodeSearch: BarcodeSearch(lookupService: _FakeLookup()),
    );
  });

  tearDown(() => controller.dispose());

  test('load more keeps the submitted query, not unsubmitted text', () async {
    controller.updateSearchQuery('naruto');
    await controller.searchSeries();
    controller.updateSearchQuery('one piece');

    await controller.loadMoreResults();

    expect(gateway.calls.last.query, 'naruto');
    expect(gateway.calls.last.page, 2);
  });

  test('a failed load more keeps the results and waits for a retry', () async {
    controller.updateSearchQuery('naruto');
    await controller.searchSeries();
    gateway.fail = true;

    await controller.loadMoreResults();

    expect(controller.loadMoreFailed, isTrue);
    expect(controller.error, isNull);
    expect(controller.searchResults, hasLength(AppConstants.defaultPageLimit));

    gateway.fail = false;
    await controller.retryLoadMore();

    expect(controller.loadMoreFailed, isFalse);
    expect(gateway.calls.last.page, 2);
    expect(
      controller.searchResults,
      hasLength(AppConstants.defaultPageLimit * 2),
    );
  });

  test('a scan searches series without leftover tab or filters', () async {
    controller.setType(BrowseType.publishers);
    controller.updateFilters(SearchFilters(genre: ['action']));

    final failure = await controller.handleBarcodeScan('9780000000000');

    expect(failure, isNull);
    expect(controller.currentType, BrowseType.series);
    expect(gateway.calls.last.query, 'Frieren');
    expect(gateway.calls.last.filters.isEmpty, isTrue);
  });

  test('a scan whose search fails is not reported as no series', () async {
    gateway.fail = true;

    final failure = await controller.handleBarcodeScan('9780000000000');

    expect(failure, BarcodeSearchFailure.searchFailed.messageKey);
  });

  testWidgets('a failed search does not go on with the next page', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          controller: controller.scrollController,
          children: const [SizedBox(height: 10)],
        ),
      ),
    );
    gateway.fail = true;
    controller.updateSearchQuery('naruto');
    await controller.searchSeries();
    controller.checkScroll();
    expect(gateway.calls, hasLength(1));
  });

  test('leaving search forgets the order of the publishers', () async {
    controller.setType(BrowseType.publishers);
    controller.setPublisherSort('name_asc');
    controller.exitSearch();
    expect(controller.publisherSort, isNull);
  });

  test('leaving search on the publishers tab fires no request', () async {
    controller.setType(BrowseType.publishers);
    await Future<void>.delayed(Duration.zero);
    final before = gateway.publisherCalls.length;

    controller.exitSearch();
    await Future<void>.delayed(Duration.zero);

    expect(gateway.publisherCalls.length, before);
    expect(controller.searchResults, isEmpty);
  });

  test('a typed query offers relevance alone and keeps the stored sort', () {
    controller.updateFilters(SearchFilters(sortBy: 'score_desc'));
    expect(controller.sortsByRelevance.value, isFalse);

    controller.searchController.text = 'frieren';
    expect(controller.sortsByRelevance.value, isTrue);
    expect(controller.currentFilters.sortBy, 'score_desc');

    controller.searchController.clear();
    expect(controller.sortsByRelevance.value, isFalse);
    expect(controller.currentFilters.sortBy, 'score_desc');
  });

  test('clearing a searched query reloads under the stored sort', () async {
    controller.updateFilters(SearchFilters(sortBy: 'score_desc'));
    controller.updateSearchQuery('frieren');
    await controller.searchSeries();
    final before = gateway.calls.length;

    controller.updateSearchQuery('');
    await Future<void>.delayed(Duration.zero);

    expect(gateway.calls, hasLength(before + 1));
    expect(gateway.calls.last.query, isEmpty);
    expect(gateway.calls.last.filters.sortBy, 'score_desc');
  });
}
