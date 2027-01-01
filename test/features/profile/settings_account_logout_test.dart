import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/screens/settings_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';

class _SignedInAuth extends Fake implements ProfileAuthService {
  int logouts = 0;

  @override
  bool get isLoggedIn => true;
  @override
  MbProfile? get cachedProfile => null;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
  @override
  Future<void> logout() async => logouts++;
}

Future<void> _openAccountAndLogOut(WidgetTester tester) async {
  await tester.tap(find.text('Open Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.person_outline));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.logout_outlined));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(FilledButton));
  await tester.pumpAndSettle();
}

Widget _app() => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => SettingsScreen.show(context),
        child: const Text('Open Settings'),
      ),
    ),
  ),
);

void main() {
  late _SignedInAuth auth;

  setUp(() async {
    await resetServiceLocator();
    auth = _SignedInAuth();
    getIt
      ..registerSingleton<LoggingService>(LoggingService())
      ..registerSingleton<ProfileAuthService>(auth)
      ..registerSingleton<LibraryService>(FakeLibrary(const []));
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
  });

  tearDown(resetServiceLocator);

  testWidgets('logout in the landscape settings dialog keeps the home route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await _openAccountAndLogOut(tester);

    expect(auth.logouts, 1);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('logout on the portrait account page returns to the caller', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await _openAccountAndLogOut(tester);

    expect(auth.logouts, 1);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.text('Open Settings'), findsOneWidget);
  });
}
