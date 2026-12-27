import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_suggestions_panel.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/library/widgets/sync_progress_overlay.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item_content.dart';

import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  final search = find.byType(LibrarySearchBar);
  final field = find.descendant(
    of: search,
    matching: find.byType(EditableText),
  );
  final open = find.byKey(const ValueKey('library_open_search'));
  final lists = find.byKey(const ValueKey('library_open_lists'));
  final tabs = find.byType(LibraryTabBar);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pump(
    WidgetTester tester,
    LibrarySearchPosition position, {
    Size size = const Size(420, 900),
    AppListStyle style = AppListStyle.comfortable,
    int columns = 0,
    Widget? home,
  }) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment());
      final settings = SettingsManager();
      await settings.setLibrarySearchPosition(position);
      await settings.setListStyle(style);
      await settings.setGridColumnCount(columns);
      await settings.setDefaultStartPage(AppStartPage.library);
      await settings.setAutoSuggestLibrary(true);
    });
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home ?? const LibraryScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  /// The parts of an entry that can be seen, not the box they are laid out in.
  Rect visible(WidgetTester tester, AppListStyle style) {
    final parts = style.isGrid
        ? [
            find.descendant(
              of: find.byType(Card),
              matching: find.byType(Material),
            ),
          ]
        : [find.byType(EntryProgressBar)];
    final covers = find.descendant(
      of: find.byType(EntryListItem),
      matching: find.byType(ClipRRect),
    );
    return [
      for (final part in [...parts, covers])
        for (final e in part.evaluate())
          tester.getRect(find.byElementPredicate((other) => other == e)),
    ].reduce((a, b) => a.expandToInclude(b));
  }

  group('the tabs start at the visible edge of the series', () {
    for (final (name, style, columns, size, right) in [
      ('phone', AppListStyle.comfortable, 0, const Size(420, 900), 0.0),
      ('phone', AppListStyle.coverOnlyGrid, 0, const Size(420, 900), 0.0),
      ('tablet', AppListStyle.comfortable, 0, const Size(900, 1280), 0.0),
      ('tablet', AppListStyle.coverOnlyGrid, 3, const Size(900, 1280), 0.0),
      ('sideways', AppListStyle.comfortable, 0, const Size(915, 411), 0.0),
      ('sideways', AppListStyle.comfortable, 0, const Size(915, 411), 40.0),
      ('sideways', AppListStyle.compactGrid, 0, const Size(915, 411), 40.0),
      ('tablet', AppListStyle.comfortable, 0, const Size(1280, 800), 0.0),
    ]) {
      testWidgets('$name $size, ${style.name}, ${right.round()} kept free', (
        tester,
      ) async {
        await pump(
          tester,
          LibrarySearchPosition.top,
          style: style,
          columns: columns,
          size: size,
          home: MainScreen(),
        );
        tester.view
          ..padding = FakeViewPadding(right: right)
          ..viewPadding = FakeViewPadding(right: right);
        await settle(tester);
        final strip = find.descendant(of: tabs, matching: find.byType(TabBar));
        final pill =
            tester
                .getRect(
                  find.descendant(of: strip, matching: find.byType(Tab)).first,
                )
                .left +
            tester.widget<TabBar>(strip).indicatorPadding.resolve(null).left;
        expect(pill, closeTo(visible(tester, style).left, 0.5));
        if (right > 0) {
          await SettingsManager().setLibrarySearchPosition(
            LibrarySearchPosition.icon,
          );
          await settle(tester);
          await tester.tap(open);
          await settle(tester);
          final box = tester.getRect(search);
          final entries = visible(tester, style);
          expect(box.left, closeTo(entries.left, 0.5));
          final clear = entries.right.clamp(0, size.width - right);
          expect(box.right, closeTo(clear, 0.5));
        }
        await finish(tester);
      });
    }
  });

  group('the field shares its visible edges with the series', () {
    const phone = Size(420, 900);
    const tablet = Size(900, 1280);
    for (final (style, columns, size) in [
      (AppListStyle.comfortable, 0, phone),
      (AppListStyle.minimalList, 0, phone),
      (AppListStyle.compactGrid, 0, phone),
      (AppListStyle.coverOnlyGrid, 0, phone),
      (AppListStyle.coverOnlyGrid, 2, phone),
      (AppListStyle.comfortable, 0, tablet),
      (AppListStyle.coverOnlyGrid, 3, tablet),
    ]) {
      for (final position in [
        LibrarySearchPosition.top,
        LibrarySearchPosition.bottom,
      ]) {
        testWidgets(
          '${style.name}, $columns columns, ${size.width.round()} wide, '
          '${position.name}',
          (tester) async {
            await pump(
              tester,
              position,
              style: style,
              columns: columns,
              size: size,
            );
            final box = tester.getRect(search);
            final entries = visible(tester, style);
            expect(box.left, moreOrLessEquals(entries.left, epsilon: 0.5));
            expect(box.right, moreOrLessEquals(entries.right, epsilon: 0.5));
            await finish(tester);
          },
        );
      }
    }
  });

  testWidgets('behind its icon: search left, lists beside it, title between', (
    tester,
  ) async {
    await pump(tester, LibrarySearchPosition.icon);
    expect(search, findsNothing);
    expect(tester.getCenter(open).dx, lessThan(tester.getCenter(lists).dx));
    expect(tester.getCenter(lists).dx, lessThan(110));
    final tabsAt = tester.getTopLeft(tabs);

    await tester.tap(open);
    await settle(tester);
    expect(search, findsOneWidget);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    expect(lists, findsNothing);
    expect(tester.getTopLeft(tabs), tabsAt, reason: 'the tabs do not jump');

    await tester.enterText(field, 'the');
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(search, findsNothing);
    expect(open, findsOneWidget);

    await tester.tap(open);
    await settle(tester);
    expect(tester.widget<EditableText>(field).controller.text, isEmpty);
    await finish(tester);
  });

  testWidgets('another position keeps what is typed', (tester) async {
    await pump(tester, LibrarySearchPosition.top);
    await tester.enterText(field, 'the');
    await settle(tester);
    for (final position in LibrarySearchPosition.values.reversed) {
      await SettingsManager().setLibrarySearchPosition(position);
      await settle(tester);
      expect(tester.widget<EditableText>(field).controller.text, 'the');
    }
    await finish(tester);
  });

  testWidgets('at the bottom it rests on the navigation bar', (tester) async {
    await pump(tester, LibrarySearchPosition.bottom, home: MainScreen());
    final nav = tester.getRect(find.byType(MbBottomNav));
    expect(tester.getRect(search).bottom, lessThanOrEqualTo(nav.top));
    expect(nav.top - tester.getRect(search).bottom, lessThan(16));
    expect(tester.getRect(tabs).bottom, lessThan(200));

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.tap(field);
    await tester.enterText(field, 'the');
    await settle(tester);
    final box = tester.getRect(search);
    expect(box.bottom, lessThanOrEqualTo(900 - 320));
    expect(box.bottom, greaterThan(900 - 320 - 40));

    final panel = tester.getRect(find.byType(SearchSuggestionsPanel));
    expect(panel.height, greaterThan(0));
    expect(panel.bottom, lessThanOrEqualTo(box.top));
    expect(panel.top, greaterThanOrEqualTo(0));
    await finish(tester);
  });

  testWidgets('the sync card stays clear of the bottom field', (tester) async {
    await pump(tester, LibrarySearchPosition.bottom, home: MainScreen());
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

  for (final size in sidewaysPhones) {
    for (final position in LibrarySearchPosition.values) {
      testWidgets(
        '${size.width.round()}x${size.height.round()}: ${position.name} '
        'stays above the keyboard',
        (tester) async {
          await pump(tester, position, size: size, home: MainScreen());
          turnSideways(tester, size);
          await settle(tester);
          if (position == LibrarySearchPosition.icon) {
            await tester.tap(open);
            await settle(tester);
          }
          await typeSideways(tester, field, 'the');
          final panel = tester.getRect(find.byType(SearchSuggestionsPanel));
          expect(panel.top, greaterThanOrEqualTo(0));
          await finish(tester);
        },
      );
    }
  }
}
