@Tags(['smoke'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/app_bootstrap.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_window_frame.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/navigation/screens/onboarding_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_backend.dart';
import '../support/fake_service_locator.dart';
import '../support/fake_services.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';
import 'support/error_capture.dart';
import 'support/form_factors.dart';

/// Boots the real [AppBootstrap.prepare] and [MangaBakaApp] on fake services.
class _SignInLaterAuth extends FakeAuth {
  _SignInLaterAuth() : super(signedIn: false);

  bool _signedIn = false;

  @override
  bool get isLoggedIn => _signedIn;

  void signIn() {
    _signedIn = true;
    notifyListeners();
  }
}

Future<List<FlutterErrorDetails>> _boot(
  WidgetTester tester, {
  required bool signedIn,
  ProfileAuthService? auth,
}) async {
  final errors = captureFlutterErrors();
  formFactors.first.apply(tester);
  addTearDown(() => FormFactor.reset(tester));

  await tester.runAsync(
    () => AppBootstrap.prepare(
      registerServices: () {
        registerFakeServices(
          signedIn: signedIn,
          library: signedIn ? Fixtures.library(20) : const [],
        );
        if (auth != null) {
          getIt
            ..unregister<ProfileAuthService>()
            ..registerSingleton<ProfileAuthService>(auth);
        }
      },
    ),
  );
  await tester.pumpWidget(const MangaBakaApp());
  for (var i = 0; i < 4; i++) {
    await settle(tester);
  }
  return errors;
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    LocalizationService.resetForTesting();
    ThemeController.resetForTesting();
    HttpOverrides.global = FakeBackend(populated: true);
    DesktopWindowFrame.debugOverride = true;
    await resetServiceLocator();
  });

  tearDown(() async {
    ThemeController.resetForTesting();
    await tearDownEnvironment();
  });

  testWidgets('a new user lands on onboarding', (tester) async {
    final errors = await _boot(tester, signedIn: false);

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(MainScreen), findsNothing);
    await disposeApp(tester);
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  testWidgets('a signed in user lands on the shell', (tester) async {
    final errors = await _boot(tester, signedIn: true);

    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    await disposeApp(tester);
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  testWidgets('signing in mid-onboarding keeps the user in onboarding', (
    tester,
  ) async {
    final auth = _SignInLaterAuth();
    final errors = await _boot(tester, signedIn: false, auth: auth);

    auth.signIn();
    await settle(tester);

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(MainScreen), findsNothing);
    await disposeApp(tester);
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  testWidgets('a signed in user without the flag is marked onboarded', (
    tester,
  ) async {
    final errors = await _boot(tester, signedIn: true);

    expect(SettingsManager().hasCompletedOnboarding, isTrue);
    await disposeApp(tester);
    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
