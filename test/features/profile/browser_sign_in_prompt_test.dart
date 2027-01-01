import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/lists/widgets/sign_in_prompt.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/browser_sign_in_prompt.dart';

import '../../support/test_app.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  int logins = 0;

  @override
  final ValueNotifier<bool> awaitingBrowser = ValueNotifier(false);

  @override
  Future<void> login() async {
    logins++;
    awaitingBrowser.value = true;
  }

  @override
  void cancelLogin() => awaitingBrowser.value = false;

  @override
  Future<void> reopenBrowser() async {}
}

void main() {
  late _Auth auth;

  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment(signedIn: false));
    auth = _Auth();
  });
  tearDown(tearDownEnvironment);

  Finder card() =>
      find.text(LocalizationService().translate('auth_reopen_browser'));

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
    await tester.pump();
  }

  Future<void> signInByKeyboard(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        builder: (_, child) => BrowserSignInPrompt(auth: auth, child: child!),
        home: Scaffold(body: SignInPrompt(auth: auth)),
      ),
    );
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.enter);
    expect(auth.logins, 1);
    expect(card(), findsOneWidget);
  }

  testWidgets('while it waits, the keyboard cannot sign in a second time', (
    tester,
  ) async {
    await signInByKeyboard(tester);

    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.space);

    expect(auth.logins, 1);
  });

  testWidgets('once it closes, Enter signs in again', (tester) async {
    await signInByKeyboard(tester);

    auth.cancelLogin();
    await tester.pump();
    expect(card(), findsNothing);

    await press(tester, LogicalKeyboardKey.enter);
    expect(auth.logins, 2);
  });

  testWidgets(
    'it closes while the browser is in front, and Enter still works',
    (tester) async {
      void window(AppLifecycleState state) =>
          tester.binding.handleAppLifecycleStateChanged(state);
      addTearDown(() => window(AppLifecycleState.resumed));
      await signInByKeyboard(tester);

      window(AppLifecycleState.inactive);
      await tester.pump();
      auth.cancelLogin();
      await tester.pump();
      window(AppLifecycleState.resumed);
      await tester.pump();

      await press(tester, LogicalKeyboardKey.enter);
      expect(auth.logins, 2);
    },
  );
}
