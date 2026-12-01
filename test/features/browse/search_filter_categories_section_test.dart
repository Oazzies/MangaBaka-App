import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_categories_section.dart';

void main() {
  late SearchFilters filters;

  Future<void> pumpSection(WidgetTester tester, SearchFilters initial) async {
    filters = initial;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: SearchFilterCategoriesSection(
                filters: filters,
                onFiltersChanged: (f) => setState(() => filters = f),
                l10n: LocalizationService(),
                genres: const [],
                tags: const [],
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('tag matching shows the current mode', (tester) async {
    await pumpSection(tester, SearchFilters());
    expect(find.text('match_all'), findsOneWidget);
    expect(find.text('match_any'), findsNothing);

    await pumpSection(tester, SearchFilters(tagMode: 'or'));
    expect(find.text('match_any'), findsOneWidget);
    expect(find.text('match_all'), findsNothing);
  });

  testWidgets('picking match any switches the mode and keeps the tags', (
    tester,
  ) async {
    await pumpSection(tester, SearchFilters(tag: const ['1', '2']));

    await tester.tap(find.text('match_all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('match_any'));
    await tester.pumpAndSettle();

    expect(filters.tagMode, 'or');
    expect(filters.tag, ['1', '2']);
    expect(find.text('match_any'), findsOneWidget);
  });
}
