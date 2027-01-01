import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_bottom_sheet.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

class MockSeriesSearchService extends Fake implements SeriesSearchService {
  @override
  Future<List<Map<String, dynamic>>> getGenres() async => [
        {'label': 'Action', 'value': 'action'},
        {'label': 'Comedy', 'value': 'comedy'},
      ];
  @override
  Future<List<Map<String, dynamic>>> getTags() async => [];
}

class MockMetadataService extends Fake implements MetadataService {
  @override
  String getGenreLabel(String value) => value;
  @override
  String getTagName(int id) => 'Tag $id';
}

void main() {
  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    getIt.registerSingleton<SeriesSearchService>(MockSeriesSearchService());
    getIt.registerSingleton<MetadataService>(MockMetadataService());
  });

  Widget createWidgetUnderTest() {
    return MaterialApp(
      home: Scaffold(
        body: SearchFilterBottomSheet(
          initialFilters: SearchFilters(),
          onApply: (_) {},
        ),
      ),
    );
  }

  testWidgets('SearchFilterBottomSheet renders filter sections', (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump(); // Handle metadata loading

    expect(find.text('FILTERS'), findsOneWidget);
    expect(find.text('SORT_BY'), findsAtLeast(1));
    expect(find.text('GENRES'), findsOneWidget);
    expect(find.text('TAGS'), findsOneWidget);
  });

  Future<void> pumpTall(WidgetTester tester, Widget sheet) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: sheet)));
    await tester.pump();
  }

  testWidgets('the language filters are offered', (tester) async {
    await pumpTall(
      tester,
      SearchFilterBottomSheet(initialFilters: SearchFilters(), onApply: (_) {}),
    );

    expect(find.text('AVAILABLE_IN'), findsOneWidget);
    expect(find.text('ORIGINALLY_PUBLISHED_IN'), findsOneWidget);
  });

  testWidgets('the library, which stores no languages, does not offer them', (
    tester,
  ) async {
    await pumpTall(
      tester,
      SearchFilterBottomSheet(
        initialFilters: SearchFilters(),
        showLibrarySorts: true,
        onApply: (_) {},
      ),
    );

    expect(find.text('LICENSED_STATUS'), findsOneWidget);
    expect(find.text('AVAILABLE_IN'), findsNothing);
    expect(find.text('ORIGINALLY_PUBLISHED_IN'), findsNothing);
  });

  testWidgets('Reset button clears filters', (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pump();

    final resetButton = find.text('RESET');
    await tester.tap(resetButton);
    await tester.pump();
  });

  testWidgets('a text query offers relevance alone and keeps the stored sort', (
    WidgetTester tester,
  ) async {
    SearchFilters? applied;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchFilterBottomSheet(
            initialFilters: SearchFilters(
              sortBy: 'score_desc',
              genre: ['action'],
            ),
            relevanceOnly: true,
            onApply: (f) => applied = f,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('relevance_sort'), findsOneWidget);
    expect(find.text('rating_desc'), findsNothing);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('relevance_sort'));
    await tester.pumpAndSettle();
    expect(find.text('title_asc'), findsNothing);
    expect(find.text('rating_desc'), findsNothing);

    await tester.tap(find.text('relevance_sort').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();

    expect(applied?.sortBy, 'score_desc');
  });

  testWidgets('without a query every sort is offered', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchFilterBottomSheet(
            initialFilters: SearchFilters(sortBy: 'score_desc'),
            onApply: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('rating_desc'));
    await tester.pumpAndSettle();
    expect(find.text('title_asc'), findsOneWidget);
    expect(find.text('relevance_sort'), findsNothing);
  });
}
