import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_search.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/browse_type_tabs.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_shell.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/browse_shortcuts.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';

import '../../support/fake_backend.dart';
import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';

class _NothingFound extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) => uri.path.endsWith('/search')
      ? (200, {'data': [], 'total': 0})
      : super.respond(uri);
}

void main() {
  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  String noResults() => LocalizationService().translate('no_results');

  final field = find.descendant(
    of: find.byType(SearchBarShell),
    matching: find.byType(EditableText),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<GlobalKey<BrowseScreenState>> pump(
    WidgetTester tester, {
    Widget Function(Widget browse)? around,
    FakeBackend? backend,
    Widget? home,
  }) async {
    final key = GlobalKey<BrowseScreenState>();
    await tester.runAsync(() => setUpEnvironment(const Environment()));
    if (backend != null) HttpOverrides.global = backend;
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    final browse = BrowseScreen(key: key);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home ?? around?.call(browse) ?? browse,
      ),
    );
    await settle(tester);
    return key;
  }

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('says when it starts and stops having text', (tester) async {
    await tester.runAsync(() => setUpEnvironment(const Environment()));
    var left = 0;
    final search = BrowseSearch(isSearching: () => false, onExit: () => left++);
    final active = <bool>[];
    search.addListener(() => active.add(search.isActive));

    search.text.text = 'v';
    search.text.text = 'vi';
    search.text.clear();
    expect(active, [true, false]);

    search.text.text = 'vi';
    search.exit();
    expect(left, 1);
    expect(search.text.text, isEmpty);
    expect(search.isActive, isFalse);
    search.dispose();
  });

  testWidgets('on desktop the field opens from its icon', (tester) async {
    await tester.runAsync(() => setUpEnvironment(const Environment()));
    await SettingsManager().setBrowseSearchPosition(SearchBarPosition.bottom);
    final search = BrowseSearch(isSearching: () => false, onExit: () {});
    expect(search.position, SearchBarPosition.bottom);
    search.onDesktop = true;
    expect(search.position, SearchBarPosition.icon);
    search.dispose();
  });

  testWidgets('an emptied search for staff keeps its way back', (tester) async {
    final key = await pump(tester);
    await submit(tester, 'miura');
    key.currentState!.controller.setType(BrowseType.staff);
    await settle(tester);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester);
    expect(find.byType(BrowseTypeTabs), findsOneWidget);
    expect(find.text(noResults()), findsNothing, reason: 'nothing was asked');

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(BrowseTypeTabs), findsNothing);
    expect(find.byType(BrowseShortcuts), findsOneWidget);
    await finish(tester);
  });

  testWidgets('back on another tab leaves the search alone', (tester) async {
    final tab = ValueNotifier(0);
    final key = await pump(
      tester,
      around: (browse) => ValueListenableBuilder(
        valueListenable: tab,
        builder: (_, index, _) =>
            IndexedStack(index: index, children: [browse, const SizedBox()]),
      ),
    );
    final controller = key.currentState!.controller;
    controller.startGenreSearch('action');
    await settle(tester);
    final results = controller.searchResults.length;
    expect(results, isPositive);

    tab.value = 1;
    await settle(tester);
    final route = ModalRoute.of(key.currentContext!)!;
    expect(route.popDisposition, isNot(RoutePopDisposition.doNotPop));
    expect(controller.searchResults, hasLength(results));

    tab.value = 0;
    await settle(tester);
    expect(route.popDisposition, RoutePopDisposition.doNotPop);
    await finish(tester);
  });

  testWidgets('a search without results says so', (tester) async {
    await pump(tester, backend: _NothingFound());
    await tester.enterText(field, 'asdfqwer');
    await settle(tester);
    expect(find.byType(BrowseShortcuts), findsOneWidget);
    expect(find.byType(BrowseTypeTabs), findsNothing);

    await submit(tester, 'asdfqwer');
    expect(find.byType(BrowseShortcuts), findsNothing);
    expect(find.byKey(const ValueKey('search_prompt')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester);
    expect(find.byType(BrowseShortcuts), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a publisher that is not found is not asked for again', (
    tester,
  ) async {
    final key = await pump(tester, backend: _NothingFound());
    turnSideways(tester, sidewaysPhones.last);
    await submit(tester, 'asdfqwer');
    key.currentState!.controller.setType(BrowseType.publishers);
    await settle(tester);
    await typeSideways(tester, field, 'asdf');
    expect(find.byKey(const ValueKey('publishers_prompt')), findsOneWidget);
    expect(find.text(noResults()), findsOneWidget);

    tester.view.viewInsets = FakeViewPadding.zero;
    await finish(tester);
  });

  testWidgets('on its side, the keyboard leaves room for the answer', (
    tester,
  ) async {
    await pump(tester, backend: _NothingFound());
    turnSideways(tester, sidewaysPhones.last);
    await submit(tester, 'asdfqwer');
    expect(find.byType(BrowseTypeTabs), findsOneWidget);

    await typeSideways(tester, field, 'asdf');
    expect(find.byType(BrowseTypeTabs), findsNothing);
    expect(find.byKey(const ValueKey('search_prompt')), findsOneWidget);

    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    expect(find.byType(BrowseTypeTabs), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the first filter does not move the results', (tester) async {
    await pump(
      tester,
      home: const BrowseResultsScreen(
        sortType: 'Trending',
        sortBy: 'trending_7d',
      ),
    );
    final top = tester.getRect(find.byType(EntryListItem).first).top;
    tester
        .widget<FilterChipsRow>(find.byType(FilterChipsRow))
        .onFiltersChanged(SearchFilters(genre: const ['action']));
    await settle(tester);
    expect(tester.getRect(find.byType(EntryListItem).first).top, top);
    await finish(tester);
  });
}
