import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/series_languages.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_list_item.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_language_section.dart';

void main() {
  late SearchFilters filters;

  Future<void> pumpSection(WidgetTester tester, SearchFilters initial) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    filters = initial;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SearchFilterLanguageSection(
              filters: filters,
              onFiltersChanged: (f) => setState(() => filters = f),
              l10n: LocalizationService(),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('each row edits its own filter', (tester) async {
    await pumpSection(tester, SearchFilters());

    await tester.tap(find.text('AVAILABLE_IN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('language_en'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('ORIGINALLY_PUBLISHED_IN'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(FilterListItem, 'language_ja'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(filters.availableLanguage, ['en']);
    expect(filters.availableLanguageNot, isEmpty);
    expect(filters.originalLanguage, isEmpty);
    expect(filters.originalLanguageNot, ['ja']);
  });

  testWidgets('a search finds a language further down the list', (
    tester,
  ) async {
    await pumpSection(tester, SearchFilters());

    await tester.tap(find.text('AVAILABLE_IN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'language_nl');
    await tester.pumpAndSettle();

    expect(find.byType(FilterListItem), findsOneWidget);
    expect(find.widgetWithText(FilterListItem, 'language_nl'), findsOneWidget);
  });

  testWidgets('a language too many is refused with a message', (tester) async {
    final full = [
      ...SeriesLanguages.common.where((l) => l != SeriesLanguages.chinese),
      ...SeriesLanguages.others.take(10),
    ];
    await pumpSection(tester, SearchFilters(availableLanguage: full));

    await tester.tap(find.text('AVAILABLE_IN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'language_zh');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterListItem, 'language_zh'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('too_many_languages'), findsWidgets);
    expect(filters.availableLanguage, full);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
