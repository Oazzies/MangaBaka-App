import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
