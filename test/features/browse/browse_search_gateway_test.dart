import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fixtures.dart';

class _FakeSearch extends Fake implements SeriesSearchService {
  final List<Series> page;
  String? sortBy;
  Map<String, dynamic>? extraParams;

  _FakeSearch(this.page);

  @override
  Future<SeriesSearchResult> searchSeries(
    String query, {
    String? sortBy,
    String? type,
    Map<String, dynamic>? extraParams,
  }) async {
    this.sortBy = sortBy;
    this.extraParams = extraParams;
    return SeriesSearchResult(series: [...page], total: page.length);
  }
}

class _FakePublishers extends Fake implements PublisherSearchService {}

Series _rated(int i, String rating) =>
    Series.fromSimilarJson({...Fixtures.seriesJson(i), 'rating': rating});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => '.',
        );
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
  });

  final relevanceOrder = [_rated(1, '40'), _rated(2, '90'), _rated(3, '70')];

  BrowseSearchGateway gatewayFor(_FakeSearch search) => BrowseSearchGateway(
    seriesSearchService: search,
    publisherSearchService: _FakePublishers(),
  );

  test('a query keeps the API relevance order and sends no sort', () async {
    final search = _FakeSearch(relevanceOrder);

    final page = await gatewayFor(search).fetchSeries(
      query: 'frieren',
      page: 1,
      filters: SearchFilters(sortBy: 'score_desc', genre: ['action']),
      alreadyLoaded: 0,
    );

    expect(page.items.map((s) => s.id), relevanceOrder.map((s) => s.id));
    expect(search.sortBy, isNull);
    expect(search.extraParams, isNot(contains('sort_by')));
    expect(search.extraParams, isNot(contains('rating_lower')));
    expect(search.extraParams!['genre'], ['action']);
  });

  test('without a query the chosen sort is sent', () async {
    final search = _FakeSearch(relevanceOrder);

    await gatewayFor(search).fetchSeries(
      query: '',
      page: 1,
      filters: SearchFilters(sortBy: 'score_desc'),
      alreadyLoaded: 0,
    );

    expect(search.sortBy, 'score_desc');
    expect(search.extraParams!['sort_by'], 'score_desc');
  });
}
