import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/browse/controllers/search_filter_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/tri_state_chip.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

class _FakeSearchService implements SeriesSearchService {
  bool fail = false;

  @override
  Future<List<Map<String, dynamic>>> getGenres() async {
    if (fail) throw Exception('offline');
    return [
      {'value': 'action', 'label': 'Action'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getTags() async => [
    {'id': 1, 'name': 'Isekai'},
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('vocabularies', () {
    test('load genres and tags and notify once settled', () async {
      final service = _FakeSearchService();
      final controller = SearchFilterController(searchService: service);
      var notified = 0;
      controller.addListener(() => notified++);

      expect(controller.isLoadingMetadata, isTrue);
      await controller.loadMetadata();

      expect(controller.isLoadingMetadata, isFalse);
      expect(controller.genres.single['value'], 'action');
      expect(controller.tags.single['name'], 'Isekai');
      expect(notified, 1);
    });

    test('a failed load stops loading and leaves the lists empty', () async {
      final service = _FakeSearchService()..fail = true;
      final controller = SearchFilterController(searchService: service);

      await controller.loadMetadata();

      expect(controller.isLoadingMetadata, isFalse);
      expect(controller.genres, isEmpty);
    });

    test('a load finishing after dispose does not notify', () async {
      final controller = SearchFilterController(
        searchService: _FakeSearchService(),
      );
      final load = controller.loadMetadata();
      controller.dispose();

      await expectLater(load, completes);
    });
  });

  group('tri-state', () {
    test('moves a value between include, exclude and off', () {
      var (inc, exc) = SearchFilterController.apply(
        'a',
        TriState.include,
        const [],
        const ['a'],
      );
      expect(inc, ['a']);
      expect(exc, isEmpty);

      (inc, exc) = SearchFilterController.apply(
        'a',
        TriState.exclude,
        inc,
        exc,
      );
      expect(inc, isEmpty);
      expect(exc, ['a']);
      expect(SearchFilterController.stateOf('a', inc, exc), TriState.exclude);

      (inc, exc) = SearchFilterController.apply('a', TriState.off, inc, exc);
      expect(SearchFilterController.stateOf('a', inc, exc), TriState.off);
    });

    test('never mutates the lists it is given', () {
      final inc = ['a'];
      SearchFilterController.apply('b', TriState.include, inc, const []);
      expect(inc, ['a']);
    });
  });

  group('sliders', () {
    test('rating snaps to the configured step', () {
      final snapped = SearchFilterController.snapRating(
        const RangeValues(12, 88),
        RatingSliderStep.step10,
      );
      expect(snapped, const RangeValues(10, 90));
    });

    test('a year thumb back at either end clears that bound', () {
      final bounded = SearchFilters().copyWithYear(
        publishedYearLower: 2000,
        publishedYearUpper: 2010,
      );

      final cleared = SearchFilterController.withYears(
        bounded,
        RangeValues(
          SearchFilterController.minYear.toDouble(),
          SearchFilterController.maxYear.toDouble(),
        ),
      );

      expect(cleared.publishedYearLower, isNull);
      expect(cleared.publishedYearUpper, isNull);
      expect(
        SearchFilterController.withYears(
          bounded,
          const RangeValues(1990, 2005),
        ).publishedYearLower,
        1990,
      );
    });
  });
}
