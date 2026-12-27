import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/browse/services/recent_searches.dart';
import 'package:mangabaka_app/features/browse/widgets/search/recent_searches_panel.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_shell.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';

import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

void main() {
  late FakeBackend backend;

  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  final bar = find.byType(SearchBarShell);
  final field = find.descendant(of: bar, matching: find.byType(EditableText));
  final panel = find.byType(RecentSearchesPanel);
  final shown = find
      .ancestor(of: panel, matching: find.byType(SingleChildScrollView))
      .first;

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<GlobalKey<BrowseScreenState>> pump(
    WidgetTester tester, {
    List<String> searches = const ['Berserk', 'Frieren'],
    SearchBarPosition position = SearchBarPosition.top,
    Size size = const Size(420, 900),
    Widget? home,
  }) async {
    final key = GlobalKey<BrowseScreenState>();
    await tester.runAsync(() async {
      backend = await setUpEnvironment(const Environment());
      await SettingsManager().setBrowseSearchPosition(position);
      await SettingsManager().setRecentSearches(searches);
    });
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home ?? BrowseScreen(key: key),
      ),
    );
    await settle(tester);
    return key;
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  List<String> kept() => SettingsManager().recentSearches;

  testWidgets('newest first, each once, and no more than fit', (tester) async {
    await pump(tester, searches: const []);
    for (var i = 0; i < 10; i++) {
      RecentSearches.add('Search $i');
    }
    RecentSearches.add('  search 5 ');
    RecentSearches.add('   ');
    expect(kept(), [
      'search 5',
      for (final i in [9, 8, 7, 6, 4, 3, 2]) 'Search $i',
    ]);
    expect(kept(), hasLength(RecentSearches.maxKept));
    await finish(tester);
  });

  testWidgets('the empty field offers them; a pick searches again', (
    tester,
  ) async {
    final key = await pump(tester);
    expect(panel, findsNothing);
    await tester.tap(field);
    await settle(tester);
    expect(find.text('Berserk'), findsOneWidget);
    expect(find.text('Frieren'), findsOneWidget);

    await tester.tap(find.text('Frieren'));
    await settle(tester);
    expect(panel, findsNothing);
    expect(key.currentState!.controller.currentSearchQuery, 'Frieren');
    expect(backend.requests.last.queryParameters['q'], 'Frieren');
    expect(kept(), ['Frieren', 'Berserk']);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
    await finish(tester);
  });

  testWidgets('typing puts them away, emptying the field brings them back', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field, 'z');
    await settle(tester);
    expect(panel, findsNothing);
    await tester.enterText(field, '');
    await settle(tester);
    expect(panel, findsOneWidget);
    await finish(tester);
  });

  testWidgets('a tap beside them puts them away', (tester) async {
    await pump(tester);
    await tester.tap(field);
    await settle(tester);
    await tester.tapAt(const Offset(200, 880));
    await settle(tester);
    expect(panel, findsNothing);
    await finish(tester);
  });

  testWidgets('do not flash by when the search is left', (tester) async {
    await pump(tester);
    for (final leave in <Future<void> Function()>[
      () => tester.tap(find.byIcon(Icons.arrow_back_rounded)),
      () async => tester.binding.handlePopRoute(),
    ]) {
      await tester.enterText(field, 'zzz');
      await settle(tester);
      await leave();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(panel, findsNothing, reason: 'frame $i');
      }
      await settle(tester);
    }
    await finish(tester);
  });

  testWidgets('one goes at a time, or all at once', (tester) async {
    await pump(tester, searches: const ['Berserk', 'Frieren', 'Vagabond']);
    await tester.tap(field);
    await settle(tester);
    final remove = find.descendant(
      of: panel,
      matching: find.byIcon(Icons.close_rounded),
    );
    await tester.tap(remove.at(1));
    await settle(tester);
    expect(kept(), ['Berserk', 'Vagabond']);
    expect(find.text('Frieren'), findsNothing);
    expect(panel, findsOneWidget);

    await tester.tap(find.text('Clear all'));
    await settle(tester);
    expect(kept(), isEmpty);
    expect(tester.getSize(panel).height, 0);
    await finish(tester);
  });

  testWidgets('keeps what is searched, but no links, publishers or staff', (
    tester,
  ) async {
    final key = await pump(tester, searches: const []);
    Future<void> submit(String text) async {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
    }

    await submit('zzz');
    expect(kept(), ['zzz']);
    await submit('https://myanimelist.net/manga/2/Berserk');
    expect(kept(), ['zzz']);
    await tester.binding.handlePopRoute();
    await settle(tester);

    key.currentState!.controller.setType(BrowseType.publishers);
    await submit('viz');
    key.currentState!.controller.setType(BrowseType.staff);
    await submit('miura');
    expect(kept(), ['zzz']);
    await finish(tester);
  });

  testWidgets('fit between the field and the keyboard', (tester) async {
    final many = [for (var i = 0; i < 8; i++) 'A search of some length $i'];
    for (final size in const [Size(420, 900), Size(740, 360)]) {
      for (final position in SearchBarPosition.values) {
        final keyboard = size.height > size.width ? 340.0 : 190.0;
        await pump(tester, searches: many, position: position, size: size);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        if (position == SearchBarPosition.icon) {
          await tester.tap(find.byKey(const ValueKey('section_search')));
        } else {
          await tester.tap(field);
        }
        await settle(tester);
        final box = tester.getRect(bar);
        final list = tester.getRect(shown);
        final reason = '$size $position';
        expect(list.height, greaterThan(40), reason: reason);
        expect(list.width, closeTo(box.width, 1), reason: reason);
        if (position == SearchBarPosition.bottom) {
          expect(list.bottom, lessThanOrEqualTo(box.top), reason: reason);
          expect(list.top, greaterThanOrEqualTo(0), reason: reason);
        } else {
          expect(list.top, greaterThanOrEqualTo(box.bottom), reason: reason);
          expect(
            list.bottom,
            lessThanOrEqualTo(size.height - keyboard),
            reason: reason,
          );
        }
        expect(tester.takeException(), isNull);
        await finish(tester);
      }
    }
  });

  testWidgets('the Library does not offer them', (tester) async {
    await pump(tester, home: const LibraryScreen());
    await tester.tap(field);
    await settle(tester);
    expect(panel, findsNothing);
    await finish(tester);
  });
}
