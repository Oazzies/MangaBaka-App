import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_shell.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_suggestions_panel.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/shortcut_button.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/sync_progress_overlay.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';

import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  final search = find.byType(SearchBarShell);
  final field = find.descendant(
    of: search,
    matching: find.byType(EditableText),
  );
  final open = find.byKey(const ValueKey('section_search'));

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pump(
    WidgetTester tester,
    SearchBarPosition position, {
    Widget? home,
    Size size = const Size(420, 900),
  }) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment());
      final settings = SettingsManager();
      await settings.setBrowseSearchPosition(position);
      await settings.setDefaultStartPage(AppStartPage.browse);
    });
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home ?? const BrowseScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  const results = BrowseResultsScreen(
    sortType: 'Trending',
    sortBy: 'trending_7d',
  );

  for (final (name, page) in <(String, Widget)>[
    ('Browse', const BrowseScreen()),
    ('a results page', results),
    ('Stacks', const StacksHubScreen()),
  ]) {
    testWidgets('$name keeps its field where the setting says', (tester) async {
      await pump(tester, SearchBarPosition.top, home: page);
      expect(tester.getRect(search).top, lessThan(120));
      expect(open, findsNothing);
      await tester.enterText(field, 'the');
      await settle(tester);

      await SettingsManager().setBrowseSearchPosition(SearchBarPosition.bottom);
      await settle(tester);
      expect(tester.getRect(search).bottom, greaterThan(840));
      expect(tester.widget<EditableText>(field).controller.text, 'the');

      await SettingsManager().setBrowseSearchPosition(SearchBarPosition.icon);
      await settle(tester);
      expect(tester.getRect(search).top, lessThan(60));
      expect(tester.widget<EditableText>(field).controller.text, 'the');

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(search, findsNothing);
      expect(open, findsOneWidget);
      await tester.tap(open);
      await settle(tester);
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await finish(tester);
    });

    testWidgets('$name on its side: every position stays above the keyboard', (
      tester,
    ) async {
      for (final size in sidewaysPhones) {
        for (final position in SearchBarPosition.values) {
          await pump(
            tester,
            position,
            home: KeyedSubtree(key: UniqueKey(), child: page),
            size: size,
          );
          turnSideways(tester, size);
          await settle(tester);
          if (position == SearchBarPosition.icon) {
            await tester.tap(open);
            await settle(tester);
          }
          await typeSideways(tester, field, 'the');
          await finish(tester);
          tester.view.reset();
        }
      }
    });
  }

  testWidgets('the icon of the tab is on the left, that of a page on the '
      'right', (tester) async {
    await pump(tester, SearchBarPosition.icon);
    expect(tester.getCenter(open).dx, lessThan(60));
    await pump(tester, SearchBarPosition.icon, home: results);
    expect(tester.getCenter(open).dx, greaterThan(360));
    await finish(tester);
  });

  testWidgets('the field shares its edges with the results', (tester) async {
    for (final size in const [Size(420, 900), Size(900, 1280)]) {
      for (final position in [
        SearchBarPosition.top,
        SearchBarPosition.bottom,
      ]) {
        await pump(
          tester,
          position,
          home: KeyedSubtree(key: UniqueKey(), child: results),
          size: size,
        );
        final box = tester.getRect(search);
        final entry = tester.getRect(find.byType(EntryListItem).first);
        expect(box.left, closeTo(entry.left, 6), reason: '$size $position');
        expect(box.right, closeTo(entry.right, 6), reason: '$size $position');
      }
    }
    await finish(tester);
  });

  testWidgets('on its side the field stands right over the buttons', (
    tester,
  ) async {
    for (final size in const [
      Size(760, 360),
      Size(915, 411),
      Size(1180, 820),
    ]) {
      await pump(
        tester,
        SearchBarPosition.top,
        home: MainScreen(key: UniqueKey()),
        size: size,
      );
      final box = tester.getRect(search);
      final buttons = find.byType(ShortcutButton);
      expect(box.left, closeTo(tester.getRect(buttons.first).left, 0.5));
      expect(box.right, closeTo(tester.getRect(buttons.at(3)).right, 0.5));
    }
    await finish(tester);
  });

  testWidgets('a page has one way back, also while it is searched', (
    tester,
  ) async {
    final back = find.byIcon(Icons.arrow_back_rounded);
    for (final position in SearchBarPosition.values) {
      await pump(
        tester,
        position,
        home: KeyedSubtree(key: UniqueKey(), child: results),
      );
      if (position == SearchBarPosition.icon) {
        await tester.tap(open);
        await settle(tester);
      }
      await tester.enterText(field, 'the');
      await settle(tester);
      expect(back, findsOneWidget, reason: position.name);
    }
    await finish(tester);
  });

  testWidgets('at the bottom it rests on the navigation bar, and its '
      'suggestions open upwards', (tester) async {
    await pump(tester, SearchBarPosition.bottom, home: MainScreen());
    final nav = tester.getRect(find.byType(MbBottomNav));
    expect(tester.getRect(search).bottom, lessThanOrEqualTo(nav.top));
    expect(nav.top - tester.getRect(search).bottom, lessThan(16));

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.tap(field);
    await tester.enterText(field, 'the');
    await settle(tester);
    final box = tester.getRect(search);
    expect(box.bottom, lessThanOrEqualTo(900 - 320));
    expect(box.bottom, greaterThan(900 - 320 - 40));
    final panel = tester.getRect(
      find
          .ancestor(
            of: find.byType(SearchSuggestionsPanel),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );
    expect(panel.bottom, lessThanOrEqualTo(box.top));
    expect(panel.top, greaterThanOrEqualTo(0));
    await finish(tester);
  });

  testWidgets('the sync card stays clear of the bottom field', (tester) async {
    await pump(tester, SearchBarPosition.bottom, home: MainScreen());
    getIt<LibraryService>().syncStatus.value = const LibrarySyncStatus(
      isSyncing: true,
      currentEntries: 40,
    );
    await settle(tester);
    final card = find.byType(SyncStatusCard);
    expect(
      tester.getRect(card).bottom,
      lessThanOrEqualTo(tester.getRect(search).top),
    );
    final lifted = tester.getRect(card).bottom;

    MainScreen.setTabIndex(NavTabs.home);
    await settle(tester);
    expect(tester.getRect(card).bottom, greaterThan(lifted));
    await finish(tester);
  });

  testWidgets('leaving a search on Publishers goes back to series', (
    tester,
  ) async {
    final key = GlobalKey<BrowseScreenState>();
    await pump(tester, SearchBarPosition.top, home: BrowseScreen(key: key));
    final controller = key.currentState!.controller;
    await tester.enterText(field, 'viz');
    controller.setType(BrowseType.publishers);
    await settle(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(controller.currentType, BrowseType.series);
    expect(controller.isSearchMode, isFalse);
    await finish(tester);
  });

  testWidgets('back leaves the search before the page', (tester) async {
    await pump(tester, SearchBarPosition.top);
    Navigator.of(
      tester.element(search),
    ).push(MaterialPageRoute<void>(builder: (_) => results));
    await settle(tester);
    await tester.enterText(field, 'the');
    await settle(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(BrowseResultsScreen), findsOneWidget);
    expect(tester.widget<EditableText>(field).controller.text, isEmpty);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(BrowseResultsScreen), findsNothing);
    await finish(tester);
  });
}
