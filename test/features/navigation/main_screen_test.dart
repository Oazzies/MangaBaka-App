import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/features/navigation/widgets/main_nav_rail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';

import '../../support/test_app.dart';

class MockProfileAuthService extends Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => false;
  @override
  MbProfile? get cachedProfile => null;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

void main() {
  setUp(() async {
    await resetServiceLocator();
    setupServiceLocator();
    
    getIt.unregister<ProfileAuthService>();
    getIt.registerSingleton<ProfileAuthService>(MockProfileAuthService());
    
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MainScreen starts on Browse tab by default', (WidgetTester tester) async {
    // Set mobile size to ensure the bottom bar is used instead of the rail
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(MaterialApp(
      home: MainScreen(),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(BrowseScreen), findsOneWidget);
    
    final navBar = tester.widget<MbBottomNav>(find.byType(MbBottomNav));
    expect(navBar.selectedIndex, 2);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a page gives the status bar inset to the warning bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle();
    double inset() =>
        MediaQuery.paddingOf(tester.element(find.byType(BrowseScreen))).top;
    expect(inset(), 24);

    final health = getIt<BackendHealthService>();
    for (var i = 0; i < 3; i++) {
      health.reportServerFailure(context: 'x', statusCode: 530);
    }
    await tester.pumpAndSettle();
    expect(health.isDown, isTrue);
    expect(inset(), 0);

    health.reportSuccess();
    await tester.pumpAndSettle();
    expect(inset(), 24);
    await disposeApp(tester);
  });

  group('landscape rail layout', () {
    Future<void> pumpRail(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.reset());
      await tester.pumpWidget(MaterialApp(home: MainScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(MainNavRail), findsOneWidget);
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

    testWidgets('system back closes a page opened beside the rail', (
      tester,
    ) async {
      await pumpRail(tester);
      final calls = recordPlatformCalls(tester);

      Navigator.of(tester.element(find.byType(BrowseScreen))).push(
        MaterialPageRoute<void>(builder: (_) => const Text('pushed page')),
      );
      await tester.pumpAndSettle();
      expect(find.text('pushed page'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('pushed page'), findsNothing);
      expect(find.byType(MainNavRail), findsOneWidget);
      expect(calls, isNot(contains('SystemNavigator.pop')));
      await disposeApp(tester);
    });

    testWidgets('only the rail shows a settings gear on every tab', (
      tester,
    ) async {
      await pumpRail(tester);
      final gear = find.byIcon(Icons.settings_outlined);
      final railGear = find.descendant(
        of: find.byType(MainNavRail),
        matching: gear,
      );

      for (var tab = 0; tab < 5; tab++) {
        MainScreen.setTabIndex(tab);
        await tester.pumpAndSettle();
        expect(gear, findsOneWidget, reason: 'tab $tab');
        expect(railGear, findsOneWidget, reason: 'tab $tab');
      }
      await disposeApp(tester);
    });

    testWidgets('system back on a tab root still leaves the app', (
      tester,
    ) async {
      await pumpRail(tester);
      final calls = recordPlatformCalls(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(calls, contains('SystemNavigator.pop'));
      await disposeApp(tester);
    });
  });

  testWidgets('rotating into the rail layout keeps every tab alive', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle();

    State stateOf(Type type) =>
        tester.state(find.byType(type, skipOffstage: false));
    final before = [
      for (final type in [HomeScreen, NewsScreen, ProfileScreen, BrowseScreen])
        stateOf(type),
    ];

    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    expect(find.byType(MainNavRail), findsOneWidget);

    final after = [
      for (final type in [HomeScreen, NewsScreen, ProfileScreen, BrowseScreen])
        stateOf(type),
    ];
    for (var i = 0; i < before.length; i++) {
      expect(identical(before[i], after[i]), isTrue, reason: '$i');
    }
    await disposeApp(tester);
  });
}
