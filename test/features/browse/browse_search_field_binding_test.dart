import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/browse/widgets/search/mb_search_bar.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/test_app.dart';

class _FakeGateway extends Fake implements BrowseSearchGateway {
  @override
  Future<BrowsePage<Series>> fetchSeries({
    required String query,
    required int page,
    required SearchFilters filters,
    required int alreadyLoaded,
  }) async => const BrowsePage(items: [], total: 0, hasMore: false);
}

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('the search field edits the controller browse searches with', (
    tester,
  ) async {
    final c = BrowseController(gateway: _FakeGateway());
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MBSearchBar(
            controller: c.searchController,
            onChanged: c.updateSearchQuery,
            prefetch: (_) {},
            genreLabel: (genre) => genre,
            suggestionsAllowed: false,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'frieren');
    await tester.pump();
    expect(c.sortsByRelevance.value, isTrue);

    c.startQuerySearch('dandadan', SearchFilters());
    await tester.pump();
    expect(find.text('dandadan'), findsOneWidget);

    c.exitSearch();
    await tester.pump();
    expect(find.text('dandadan'), findsNothing);
    expect(c.sortsByRelevance.value, isFalse);
    await disposeApp(tester);
  });

  testWidgets('a stored sort alone does not light the filter button '
      'during a query', (tester) async {
    final c = BrowseController(gateway: _FakeGateway())
      ..updateFilters(SearchFilters(sortBy: 'score_desc'));
    addTearDown(c.dispose);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) {
              context = ctx;
              return MBSearchBar(
                controller: c.searchController,
                initialFilters: c.currentFilters,
                sortsByRelevance: c.sortsByRelevance,
                onChanged: c.updateSearchQuery,
                prefetch: (_) {},
                genreLabel: (genre) => genre,
                suggestionsAllowed: false,
              );
            },
          ),
        ),
      ),
    );
    Color? filterColor() =>
        tester.widget<Icon>(find.byIcon(Icons.filter_list_rounded)).color;

    expect(filterColor(), context.colors.accent);

    await tester.enterText(find.byType(TextField), 'frieren');
    await tester.pump();
    expect(filterColor(), context.colors.text);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(filterColor(), context.colors.accent);
    await disposeApp(tester);
  });
}
