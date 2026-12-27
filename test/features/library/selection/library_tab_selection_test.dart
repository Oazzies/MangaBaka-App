import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/services/state_normalizer.dart';
import 'package:mangabaka_app/features/library/widgets/library_grid_list.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_selection_overlay.dart';

import '../../../support/fixtures.dart';
import '../../../support/test_app.dart';

void main() {
  setUp(() async {
    await setUpEnvironment(const Environment());
    DesktopLayout.debugOverride = false;
  });
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);

  int shownIn(String state) => Fixtures.library(Fixtures.populatedLibrarySize)
      .where(
        (e) =>
            StateNormalizer.normalize(e.state) == state &&
            SettingsManager().contentPreferences.contains(
              e.series.contentRating,
            ),
      )
      .length;

  Finder selectedCount(int n) =>
      find.text(t('lists_selected_count').replaceAll('{count}', '$n'));

  Finder selectAll(int n) => find.text(
    t('bulk_select_all_count').replaceAll('{count}', '$n').toUpperCase(),
  );

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const LibraryScreen(),
      ),
    );
    await settle(tester);
  }

  testWidgets('long press selects; select all takes the server count', (
    tester,
  ) async {
    await open(tester);
    final reading = shownIn('reading');
    await tester.longPress(
      find.text(Fixtures.libraryEntry(0).series.title).first,
    );
    await settle(tester);
    expect(selectedCount(1), findsOneWidget);
    expect(selectAll(reading), findsOneWidget);

    await tester.tap(selectAll(reading));
    await settle(tester);
    expect(selectedCount(reading), findsOneWidget);

    await tester.tap(find.text(t('paused').toUpperCase()).first);
    await settle(tester);
    expect(selectedCount(reading), findsNothing);
    await tester.tap(find.text(t('reading').toUpperCase()).first);
    await settle(tester);
    expect(selectedCount(reading), findsNothing);
    await tester.longPress(
      find.text(Fixtures.libraryEntry(0).series.title).first,
    );
    await settle(tester);
    await tester.tap(selectAll(reading));
    await settle(tester);
    expect(selectedCount(reading), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(selectedCount(reading), findsNothing);
    expect(find.byType(LibraryScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets(
    'a tab whose legacy states the server reads apart gets no offer',
    (tester) async {
      await open(tester);
      await tester.tap(find.text(t('paused').toUpperCase()).first);
      await settle(tester);
      await tester.longPress(
        find.text(Fixtures.libraryEntry(3).series.title).hitTestable().first,
      );
      await settle(tester);
      expect(shownIn('paused'), greaterThan(0));
      expect(selectAll(shownIn('paused')), findsNothing);
      expect(selectedCount(1), findsOneWidget);
      await disposeApp(tester);
    },
  );

  void search(WidgetTester tester, String text) => tester
      .widget<LibrarySearchBar>(find.byType(LibrarySearchBar))
      .onChanged(text);

  testWidgets('a text search hides select all', (tester) async {
    await open(tester);
    await tester.longPress(
      find.text(Fixtures.libraryEntry(0).series.title).first,
    );
    await settle(tester);
    expect(selectAll(shownIn('reading')), findsOneWidget);
    search(tester, Fixtures.libraryEntry(0).series.title.substring(0, 3));
    await settle(tester);
    expect(find.byKey(const ValueKey('bulk_select_all_matching')), findsOne);
    expect(
      tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('bulk_select_all_matching')),
                  matching: find.byType(AnimatedOpacity),
                )
                .first,
          )
          .opacity,
      0,
    );
    await disposeApp(tester);
  });

  testWidgets('a searched tab can still select everything it shows', (
    tester,
  ) async {
    await open(tester);
    final title = Fixtures.libraryEntry(0).series.title;
    search(tester, title);
    await settle(tester);
    await tester.longPress(find.text(title).hitTestable().first);
    await settle(tester);
    await tester.tap(find.byTooltip(t('select_all')));
    await settle(tester);
    final shown = Fixtures.library(Fixtures.populatedLibrarySize)
        .where(
          (e) =>
              e.series.title == title &&
              StateNormalizer.normalize(e.state) == 'reading' &&
              SettingsManager().contentPreferences.contains(
                e.series.contentRating,
              ),
        )
        .length;
    expect(shown, greaterThan(1));
    expect(selectedCount(shown), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('while selecting the last rows scroll clear of the bar', (
    tester,
  ) async {
    await open(tester);
    double bottomPadding() =>
        (tester
                    .widget<ListView>(
                      find
                          .descendant(
                            of: find.byType(LibraryGridList),
                            matching: find.byType(ListView),
                          )
                          .hitTestable()
                          .first,
                    )
                    .padding!
                as EdgeInsets)
            .bottom;
    expect(bottomPadding(), 0);
    await tester.longPress(
      find.text(Fixtures.libraryEntry(0).series.title).first,
    );
    await settle(tester);
    expect(bottomPadding(), LibrarySelectionOverlay.clearance);
    await disposeApp(tester);
  });
}
