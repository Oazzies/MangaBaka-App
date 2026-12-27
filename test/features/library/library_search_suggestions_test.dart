import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_suggestions_panel.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  const phone = Size(420, 900);
  final field = find.descendant(
    of: find.byType(LibrarySearchBar),
    matching: find.byType(EditableText),
  );
  final open = find.byKey(const ValueKey('library_open_search'));
  final lists = find.byKey(const ValueKey('library_open_lists'));
  final panel = find.byType(SearchSuggestionsPanel);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 350));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    LibrarySearchPosition position, {
    Size size = phone,
  }) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment());
      await SettingsManager().setLibrarySearchPosition(position);
      await SettingsManager().setDefaultStartPage(AppStartPage.library);
      await SettingsManager().setAutoSuggestLibrary(true);
    });
    turnSideways(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: MainScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  void keyboard(WidgetTester tester, double height) =>
      tester.view.viewInsets = FakeViewPadding(bottom: height);

  testWidgets('the tab strip survives opening and leaving the search', (
    tester,
  ) async {
    await pump(tester, LibrarySearchPosition.icon);
    final strip = find.descendant(
      of: find.byType(LibraryTabBar),
      matching: find.byType(TabBar),
    );
    final before = tester.state(strip);
    await tester.tap(open);
    await settle(tester);
    expect(tester.state(strip), same(before));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tester.state(strip), same(before));
    await finish(tester);
  });

  testWidgets('a suggestion above the bottom field opens its series', (
    tester,
  ) async {
    await pump(tester, LibrarySearchPosition.bottom);
    await tester.tap(field);
    keyboard(tester, 320);
    await tester.enterText(field, 'the');
    await settle(tester);
    await tester.tap(
      find.descendant(of: panel, matching: find.byType(InkWell)).first,
    );
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    await finish(tester);
  });

  testWidgets('suggestions stay on screen when the keyboard comes later', (
    tester,
  ) async {
    await pump(
      tester,
      LibrarySearchPosition.bottom,
      size: sidewaysPhones.first,
    );
    await tester.tap(field);
    await tester.enterText(field, 'the');
    await settle(tester);
    expect(tester.getRect(panel).height, greaterThan(130));

    keyboard(tester, 190);
    await tester.pump();
    await tester.pump();
    final scroller = find.ancestor(
      of: panel,
      matching: find.byType(SingleChildScrollView),
    );
    expect(tester.getRect(scroller.first).top, greaterThanOrEqualTo(24));
    await finish(tester);
  });

  for (final position in [
    LibrarySearchPosition.top,
    LibrarySearchPosition.bottom,
  ]) {
    testWidgets('${position.name}: a search that was left leaves no '
        'suggestions behind', (tester) async {
      await pump(tester, position);
      await tester.tap(field);
      await tester.enterText(field, 'the');
      await settle(tester);
      expect(panel, findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(panel, findsNothing);

      await tester.tap(field);
      await settle(tester);
      expect(panel, findsNothing);
      await finish(tester);
    });
  }

  testWidgets('sideways the title row goes with the keyboard, not the focus', (
    tester,
  ) async {
    await pump(tester, LibrarySearchPosition.bottom, size: sidewaysPhones.last);
    expect(lists, findsOneWidget);
    await tester.tap(field);
    await settle(tester);
    expect(lists, findsOneWidget);

    keyboard(tester, 190);
    await settle(tester);
    expect(lists, findsNothing);

    tester.widget<EditableText>(field).focusNode.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);

    keyboard(tester, 0);
    await settle(tester);
    expect(lists, findsOneWidget);
    await finish(tester);
  });
}
