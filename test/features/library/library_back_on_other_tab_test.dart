import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> openLibrary(WidgetTester tester) async {
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 892);
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => SettingsManager().setDefaultStartPage(AppStartPage.library),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: MainScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  Future<void> goTo(WidgetTester tester, int tab) async {
    MainScreen.setTabIndex(tab);
    await settle(tester);
  }

  testWidgets('Back on another tab keeps the Library search', (tester) async {
    await openLibrary(tester);
    final field = find.descendant(
      of: find.byType(LibrarySearchBar),
      matching: find.byType(EditableText),
    );
    String text() => tester.widget<EditableText>(field).controller.text;
    await tester.enterText(field, 'abc');
    await settle(tester);

    await goTo(tester, NavTabs.news);
    await back(tester);
    await goTo(tester, NavTabs.library);
    expect(text(), 'abc');

    await back(tester);
    expect(text(), isEmpty);
    await disposeApp(tester);
  });

  testWidgets('Back on another tab keeps the Library selection', (
    tester,
  ) async {
    await openLibrary(tester);
    final selected = find.text('1 selected');
    await tester.longPress(find.byType(EntryListItem).first);
    await settle(tester);
    expect(selected, findsOneWidget);

    await goTo(tester, NavTabs.news);
    await back(tester);
    await goTo(tester, NavTabs.library);
    expect(selected, findsOneWidget);

    await back(tester);
    expect(selected, findsNothing);
    await disposeApp(tester);
  });
}
