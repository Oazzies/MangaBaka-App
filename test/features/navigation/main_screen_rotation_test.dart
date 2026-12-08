import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/design/mb_icons.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/navigation/widgets/main_nav_rail.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

const _portrait = Size(400, 800);
const _landscape = Size(900, 600);

void main() {
  setUp(() async {
    await setUpEnvironment(const Environment());
    await SettingsManager().setDefaultStartPage(AppStartPage.browse);
    DesktopLayout.debugOverride = false;
  });

  tearDown(tearDownEnvironment);

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: MainScreen()));
    await settle(tester);
  }

  Future<void> rotateTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await settle(tester);
  }

  Future<void> openSeriesThenPage(WidgetTester tester) async {
    final navigator = Navigator.of(tester.element(find.byType(BrowseScreen)));
    navigator.push(
      AppTransitions.slideUp(SeriesDetailScreen(series: Fixtures.series(2))),
    );
    await settle(tester);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('second page')),
      ),
    );
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  List<String> recordPlatformCalls(WidgetTester tester) {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return calls;
  }

  final series = find.byType(SeriesDetailScreen);
  final second = find.text('second page');
  final bottomBar = find.byType(MbBottomNav);
  final rail = find.byType(MainNavRail);

  testWidgets('rotating into the rail keeps the open screens beside it', (
    tester,
  ) async {
    await pumpAt(tester, _portrait);
    await openSeriesThenPage(tester);

    await rotateTo(tester, _landscape);
    expect(second, findsOneWidget);
    expect(rail, findsOneWidget);

    await back(tester);
    expect(series, findsOneWidget);
    expect(rail, findsOneWidget);

    await back(tester);
    expect(series, findsNothing);
    expect(find.byType(BrowseScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('rotating out of the rail keeps the open screens', (
    tester,
  ) async {
    await pumpAt(tester, _landscape);
    await openSeriesThenPage(tester);

    await rotateTo(tester, _portrait);
    expect(second, findsOneWidget);
    expect(bottomBar, findsNothing);

    await back(tester);
    expect(series, findsOneWidget);
    expect(bottomBar, findsNothing);

    await back(tester);
    expect(series, findsNothing);
    expect(bottomBar, findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the landscape bottom bar layout keeps screens across rotation', (
    tester,
  ) async {
    await SettingsManager().setLandscapeAppBarPosition(
      LandscapeAppBarPosition.bottom,
    );
    await pumpAt(tester, _landscape);
    await openSeriesThenPage(tester);

    await rotateTo(tester, _portrait);
    expect(second, findsOneWidget);
    await rotateTo(tester, _landscape);
    expect(second, findsOneWidget);
    expect(bottomBar, findsNothing);

    await back(tester);
    await back(tester);
    expect(bottomBar, findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the bottom bar hides under an open screen and returns on pop', (
    tester,
  ) async {
    await pumpAt(tester, _portrait);
    expect(bottomBar, findsOneWidget);

    Navigator.of(tester.element(find.byType(BrowseScreen))).push(
      AppTransitions.slideUp(SeriesDetailScreen(series: Fixtures.series(2))),
    );
    await settle(tester);
    expect(series, findsOneWidget);
    expect(bottomBar, findsNothing);
    expect(
      tester.getRect(series).bottom,
      tester.view.physicalSize.height,
      reason: 'the screen covers the bar slot',
    );

    await back(tester);
    expect(series, findsNothing);
    expect(bottomBar, findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('system back pops the open screen before leaving the app', (
    tester,
  ) async {
    await pumpAt(tester, _portrait);
    final calls = recordPlatformCalls(tester);
    await openSeriesThenPage(tester);

    await back(tester);
    await back(tester);
    expect(series, findsNothing);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await back(tester);
    expect(calls, contains('SystemNavigator.pop'));
    await disposeApp(tester);
  });

  testWidgets('tapping the current tab in the rail returns to its root', (
    tester,
  ) async {
    await pumpAt(tester, _landscape);
    await openSeriesThenPage(tester);

    await tester.tap(
      find.descendant(of: rail, matching: find.byIcon(MbIcons.compassFill)),
    );
    await settle(tester);

    expect(second, findsNothing);
    expect(series, findsNothing);
    expect(find.byType(BrowseScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('switching to the current tab from code returns to its root', (
    tester,
  ) async {
    await pumpAt(tester, _portrait);
    await openSeriesThenPage(tester);

    MainScreen.setTabIndex(NavTabs.browse);
    await settle(tester);

    expect(series, findsNothing);
    expect(bottomBar, findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('keyboard back closes an open screen, not the tab root', (
    tester,
  ) async {
    await pumpAt(tester, _portrait);
    expect(MainScreen.popOpenScreen(), isFalse);
    await openSeriesThenPage(tester);

    expect(MainScreen.popOpenScreen(), isTrue);
    await settle(tester);
    expect(second, findsNothing);
    expect(series, findsOneWidget);
    await disposeApp(tester);
  });
}
