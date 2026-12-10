import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/services/state_normalizer.dart';
import 'package:mangabaka_app/features/lists/widgets/lists_selection_bar.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../support/fixtures.dart';
import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);

  final firstTitle = Fixtures.libraryEntry(0).series.title;

  Finder selectedCount(int n) =>
      find.text(t('lists_selected_count').replaceAll('{count}', '$n'));

  Finder selectAll(int n) => find.text(
    t('bulk_select_all_count').replaceAll('{count}', '$n').toUpperCase(),
  );

  int shownIn(String state) => Fixtures.library(Fixtures.populatedLibrarySize)
      .where(
        (e) =>
            StateNormalizer.normalize(e.state) == state &&
            SettingsManager().contentPreferences.contains(
              e.series.contentRating,
            ),
      )
      .length;

  int reading() => shownIn('reading');
  int paused() => shownIn('paused');

  Future<void> open(WidgetTester tester) async {
    applyViewport(tester, WindowSizes.desktop().first);
    addTearDown(() => resetViewport(tester));
    await tester.pumpWidget(desktopApp(destination: NavTabs.library));
    await settle(tester);
  }

  testWidgets('long press selects in the whole library', (tester) async {
    await open(tester);
    await tester.longPress(find.text(firstTitle).first);
    await settle(tester);
    expect(selectedCount(1), findsOneWidget);
    expect(find.byTooltip(t('status')), findsOneWidget);
    expect(find.byTooltip(t('lists_remove_from_list')), findsNothing);

    await tester.tap(selectAll(reading()));
    await settle(tester);
    expect(selectedCount(reading()), findsOneWidget);

    await tester.tap(find.text(t('paused')).first);
    await settle(tester);
    expect(selectedCount(reading()), findsNothing);

    await tester.tap(find.byKey(const ValueKey('desktop_library_select')));
    await settle(tester);
    await tester.tap(find.byTooltip(t('select_all')));
    await settle(tester);
    expect(selectedCount(paused()), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the select button turns taps into selection', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('desktop_library_select')));
    await settle(tester);
    expect(selectedCount(0), findsOneWidget);

    await tester.tap(find.text(firstTitle).first);
    await settle(tester);
    expect(selectedCount(1), findsOneWidget);
    expect(find.byType(SeriesDetailScreen), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(ListsSelectionBar),
        matching: find.byTooltip(t('close')),
      ),
    );
    await settle(tester);
    await tester.tap(find.text(firstTitle).first);
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a list scope keeps remove from list beside the bulk actions', (
    tester,
  ) async {
    await open(tester);
    final favourites = Fixtures.libraryListsJson().first;
    await tester.tap(
      find.byKey(ValueKey('desktop_list_row_${favourites['id']}')),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('desktop_library_select')));
    await settle(tester);
    expect(selectedCount(0), findsOneWidget);
    expect(find.byTooltip(t('lists_remove_from_list')), findsOneWidget);
    expect(find.byTooltip(t('status')), findsOneWidget);
    await disposeApp(tester);
  });
}
