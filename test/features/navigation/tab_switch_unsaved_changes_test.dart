import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/news/desktop_news_screen.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/shell/desktop_sidebar.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';

import '../../support/test_app.dart';

const _words = 'my unsaved words';

final _keep = find.text('Keep editing');
final _discard = find.text('Discard');

typedef _Layout = ({
  String name,
  Size size,
  bool desktop,
  Type menu,
  Type profile,
  Type news,
});

const List<_Layout> _layouts = [
  (
    name: 'desktop',
    size: Size(1400, 900),
    desktop: true,
    menu: DesktopSidebar,
    profile: DesktopProfileScreen,
    news: DesktopNewsScreen,
  ),
  (
    name: 'a phone on its side',
    size: Size(892, 412),
    desktop: false,
    menu: MbNavRail,
    profile: ProfileScreen,
    news: NewsScreen,
  ),
];

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Finder menuItem(_Layout layout, int tab) => find
      .descendant(
        of: find.byType(layout.menu),
        matching: find.byWidgetPredicate(
          (w) => w is Icon && w.icon == navItems[tab].icon,
        ),
      )
      .first;

  Future<void> openEditor(
    WidgetTester tester,
    _Layout layout,
    Widget editor,
  ) async {
    DesktopLayout.debugOverride = layout.desktop;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = layout.size;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => SettingsManager().setDefaultStartPage(AppStartPage.home),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: MainScreen(),
      ),
    );
    await settle(tester);
    MainScreen.setTabIndex(NavTabs.profile);
    await settle(tester);
    unawaited(
      Navigator.of(
        tester.element(find.byType(layout.profile)),
      ).push(MaterialPageRoute<Object?>(builder: (_) => editor)),
    );
    await settle(tester);
  }

  Future<void> write(WidgetTester tester, Type editor) async {
    await tester.enterText(
      find
          .descendant(
            of: find.byType(editor),
            matching: find.byType(EditableText),
          )
          .first,
      _words,
    );
    await settle(tester);
  }

  for (final layout in _layouts) {
    for (final (name, type, editor) in const [
      ('stack editor', StackEditorScreen, StackEditorScreen()),
      ('profile editor', ProfileEditorScreen, ProfileEditorScreen()),
    ]) {
      testWidgets('$name on ${layout.name} asks before a tab switch', (
        tester,
      ) async {
        await openEditor(tester, layout, editor);
        await write(tester, type);

        await tester.tap(menuItem(layout, NavTabs.news));
        await settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget);

        await tester.tap(_keep);
        await settle(tester);
        expect(find.text(_words), findsWidgets);
        expect(find.byType(layout.news).hitTestable(), findsNothing);

        await tester.tap(menuItem(layout, NavTabs.news));
        await settle(tester);
        await tester.tap(_discard);
        await settle(tester);
        expect(find.byType(type, skipOffstage: false), findsNothing);
        expect(find.byType(layout.news).hitTestable(), findsOneWidget);
        await disposeApp(tester);
      });

      testWidgets('$name on ${layout.name} without changes just closes', (
        tester,
      ) async {
        await openEditor(tester, layout, editor);

        await tester.tap(menuItem(layout, NavTabs.news));
        await settle(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(layout.news).hitTestable(), findsOneWidget);
        await disposeApp(tester);
      });
    }
  }

  testWidgets('Forward keeps its history when the switch is called off', (
    tester,
  ) async {
    await openEditor(tester, _layouts.first, const SizedBox());
    final shell = DesktopShell.current!;
    shell
      ..select(NavTabs.news)
      ..goBack();
    await settle(tester);
    expect(shell.selectedIndex, NavTabs.profile);

    unawaited(
      StackEditorScreen.open(tester.element(find.byType(DesktopProfileScreen))),
    );
    await settle(tester);
    await write(tester, StackEditorScreen);

    shell.goForward();
    await settle(tester);
    await tester.tap(_keep);
    await settle(tester);
    expect(shell.selectedIndex, NavTabs.profile);

    shell.goForward();
    await settle(tester);
    await tester.tap(_discard);
    await settle(tester);
    expect(shell.selectedIndex, NavTabs.news);
    shell.goBack();
    await settle(tester);
    expect(shell.selectedIndex, NavTabs.profile);
    await disposeApp(tester);
  });
}
