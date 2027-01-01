import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/controllers/series_filter_drawer_controller.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_filter_sections.dart';

class _FakeSearchService extends Fake implements SeriesSearchService {}

void main() {
  testWidgets('a language joins what was picked on the series page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = SeriesFilterDrawerController(
      vsync: tester,
      searchService: _FakeSearchService(),
    )..replaceFilters(SearchFilters(genre: const ['action']));
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) =>
                  SeriesFilterSections(controller: controller),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('ORIGINALLY_PUBLISHED_IN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('language_ko'));
    await tester.pumpAndSettle();

    expect(controller.filters?.originalLanguage, ['ko']);
    expect(controller.filters?.genre, ['action']);
  });
}
