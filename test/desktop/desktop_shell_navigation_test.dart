import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/screens/news/desktop_news_screen.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';

import '../support/fake_backend.dart';
import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';

void main() {
  late FakeBackend backend;

  setUpAll(loadAppFonts);
  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<NavigatorState> openNews(WidgetTester tester) async {
    applyViewport(tester, WindowSizes.desktop().first);
    addTearDown(() => resetViewport(tester));
    await tester.pumpWidget(desktopApp(destination: NavTabs.news));
    await settle(tester);
    return Navigator.of(tester.element(find.byType(DesktopNewsScreen)));
  }

  Future<void> pressRefresh(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
  }

  testWidgets('Ctrl+R leaves a tab hidden under a detail page alone', (
    tester,
  ) async {
    final content = await openNews(tester);
    content.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('detail')),
      ),
    );
    await settle(tester);

    final before = backend.requests.length;
    await pressRefresh(tester);
    expect(backend.requests.length, before);

    content.pop();
    await settle(tester);
    await pressRefresh(tester);
    expect(backend.requests.length, greaterThan(before));
    await disposeApp(tester);
  });

  testWidgets('Forward rebuilds a page with its route options', (tester) async {
    final content = await openNews(tester);
    content.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        maintainState: false,
        builder: (_) => const Scaffold(body: Text('detail')),
      ),
    );
    await settle(tester);

    DesktopShell.current!.goBack();
    await settle(tester);
    expect(find.text('detail'), findsNothing);
    DesktopShell.current!.goForward();
    await settle(tester);

    final route = ModalRoute.of(tester.element(find.text('detail')))!;
    expect((route as PageRoute).fullscreenDialog, isTrue);
    expect(route.maintainState, isFalse);
    await disposeApp(tester);
  });
}
