import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/profile/widgets/login/mb_login_button.dart';

import '../../support/fake_backend.dart';
import '../../support/fake_services.dart';
import '../../support/test_app.dart';

class _OfflineAuth extends FakeAuth {
  final bool cached;
  bool offline = false;
  Completer<void>? hold;
  int logins = 0;

  _OfflineAuth({super.signedIn = true, this.cached = true});

  @override
  MbProfile? get cachedProfile => cached ? super.cachedProfile : null;

  @override
  Future<MbProfile> fetchProfile({bool forceRefresh = false}) async {
    await hold?.future;
    if (offline) throw NetworkException(message: 'offline');
    return super.fetchProfile();
  }

  @override
  Future<void> login() async {
    logins++;
    if (offline) throw NetworkException(message: 'offline');
  }
}

void main() {
  setUpAll(loadAppFonts);
  late FakeBackend backend;
  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);
  Finder offlineText() => find.text(t('error_network'));

  // Desktop buttons and the sign-in button write their label in capitals.
  Finder button(String key) =>
      find.textContaining(RegExp('^${t(key)}\$', caseSensitive: false));

  Future<_OfflineAuth> useAuth(_OfflineAuth auth) async {
    await getIt.unregister<ProfileAuthService>();
    getIt.registerSingleton<ProfileAuthService>(auth);
    return auth;
  }

  Future<void> show(WidgetTester tester, {bool desktop = false}) async {
    DesktopLayout.debugOverride = desktop;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = desktop ? const Size(1400, 900) : const Size(412, 892);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: desktop
            ? const Scaffold(body: DesktopProfileScreen())
            : const ProfileScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> pull(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 1));
  }

  group('phone', () {
    testWidgets('a refresh keeps the page while it loads', (tester) async {
      final auth = await useAuth(_OfflineAuth());
      await show(tester);
      expect(find.byType(ProfileHeader), findsOneWidget);

      auth.hold = Completer();
      await pull(tester);
      expect(find.byType(ProfileHeader), findsOneWidget);
      auth.hold!.complete();
      await settle(tester);
      await disposeApp(tester);
    });

    testWidgets('a refresh loads the stacks row again', (tester) async {
      await useAuth(_OfflineAuth());
      await show(tester);
      int loads() => backend.requests
          .where((uri) => uri.path.endsWith('/my/stacks'))
          .length;
      final before = loads();
      expect(before, greaterThan(0));

      await pull(tester);
      await settle(tester);
      expect(loads(), before + 1);
      await disposeApp(tester);
    });

    testWidgets('a failed refresh keeps the page and says so', (tester) async {
      final auth = await useAuth(_OfflineAuth());
      await show(tester);

      auth.offline = true;
      await pull(tester);
      await settle(tester);
      expect(find.byType(ProfileHeader), findsOneWidget);
      expect(offlineText(), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('without a profile Retry loads it', (tester) async {
      final auth = await useAuth(_OfflineAuth(cached: false)..offline = true);
      await show(tester);
      expect(offlineText(), findsOneWidget);

      auth.offline = false;
      await tester.tap(button('retry'));
      await settle(tester);
      expect(find.byType(ProfileHeader), findsOneWidget);
      expect(auth.logins, 0);
      await disposeApp(tester);
    });

    testWidgets('a failed sign-in can be tried again', (tester) async {
      final auth = await useAuth(_OfflineAuth(signedIn: false)..offline = true);
      await show(tester);
      await tester.tap(find.byType(MBLoginButton));
      await settle(tester);
      expect(offlineText(), findsOneWidget);

      await tester.tap(find.byType(MBLoginButton));
      await settle(tester);
      expect(auth.logins, 2);
      await disposeApp(tester);
    });
  });

  group('desktop', () {
    testWidgets('a failed refresh keeps the page and says so', (tester) async {
      final auth = await useAuth(_OfflineAuth());
      await show(tester, desktop: true);

      auth
        ..offline = true
        ..hold = Completer();
      unawaited(
        tester
            .state<DesktopProfileScreenState>(find.byType(DesktopProfileScreen))
            .refresh(),
      );
      await tester.pump();
      expect(find.byType(ProfileHeader), findsOneWidget);

      auth.hold!.complete();
      await settle(tester);
      expect(find.byType(ProfileHeader), findsOneWidget);
      expect(offlineText(), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Retry loads the profile instead of signing in', (
      tester,
    ) async {
      final auth = await useAuth(_OfflineAuth(cached: false)..offline = true);
      await show(tester, desktop: true);
      expect(offlineText(), findsOneWidget);

      auth.offline = false;
      await tester.tap(button('retry'));
      await settle(tester);
      expect(auth.logins, 0);
      expect(find.byType(ProfileHeader), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Retry after a failed sign-in signs in again', (tester) async {
      final auth = await useAuth(_OfflineAuth(signedIn: false)..offline = true);
      await show(tester, desktop: true);
      await tester.tap(button('login_with'));
      await settle(tester);
      expect(offlineText(), findsOneWidget);

      await tester.tap(button('retry'));
      await settle(tester);
      expect(auth.logins, 2);
      await disposeApp(tester);
    });
  });
}
