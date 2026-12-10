import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_auth_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScopedAuth extends ChangeNotifier
    with Fake
    implements ProfileAuthService {
  bool signedIn;
  Set<String> granted;
  Set<String> grantOnLogin;
  int logins = 0;

  _ScopedAuth({
    this.signedIn = true,
    this.granted = const {},
    this.grantOnLogin = const {},
  });

  @override
  bool get isLoggedIn => signedIn;

  @override
  bool hasScopes(Iterable<String> required) =>
      signedIn && required.every(granted.contains);

  @override
  Future<void> login() async {
    logins++;
    signedIn = true;
    granted = {...granted, ...grantOnLogin};
  }
}

const _profileWrite = ScopeGate(
  scopes: [AppConstants.profileWriteScope],
  icon: Icons.edit_rounded,
  signInTitleKey: 'stacks_sign_in_title',
  signInBodyKey: 'stacks_sign_in_body',
  reconnectTitleKey: 'stacks_reconnect_title',
  reconnectBodyKey: 'stacks_reconnect_body',
  reconnectActionKey: 'stacks_reconnect_action',
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    LocalizationService.resetForTesting();
    await LocalizationService().init();
  });

  tearDown(resetServiceLocator);

  group('accessOf', () {
    test('signed out', () {
      expect(
        _profileWrite.accessOf(_ScopedAuth(signedIn: false)),
        ScopeAccess.signedOut,
      );
    });

    test('a grant without the scope needs a new sign-in', () {
      final auth = _ScopedAuth(granted: AppConstants.stackOauthScopes.toSet());
      expect(_profileWrite.accessOf(auth), ScopeAccess.needsReconnect);
      expect(stackAccess(auth), ScopeAccess.ready);
    });

    test('a grant with the scope is ready', () {
      final auth = _ScopedAuth(granted: {AppConstants.profileWriteScope});
      expect(_profileWrite.accessOf(auth), ScopeAccess.ready);
      expect(stackAccess(auth), ScopeAccess.needsReconnect);
    });
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets('ready asks nothing', (tester) async {
    final context = await pumpHost(tester);
    final auth = _ScopedAuth(granted: {AppConstants.profileWriteScope});
    expect(await ensureScopeAccess(context, auth, _profileWrite), isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(auth.logins, 0);
  });

  testWidgets('needs reconnect asks, and cancelling never signs in', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    final auth = _ScopedAuth(granted: {'profile'});
    final result = ensureScopeAccess(context, auth, _profileWrite);
    await tester.pumpAndSettle();
    final l10n = LocalizationService();
    expect(find.text(l10n.translate('stacks_reconnect_title')), findsOneWidget);
    await tester.tap(find.text(l10n.translate('cancel')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(auth.logins, 0);
  });

  testWidgets('signing in again that grants the scope passes the gate', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    final auth = _ScopedAuth(
      granted: {'profile'},
      grantOnLogin: {AppConstants.profileWriteScope},
    );
    final result = ensureScopeAccess(context, auth, _profileWrite);
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(LocalizationService().translate('stacks_reconnect_action')),
    );
    await tester.pumpAndSettle();
    expect(await result, isTrue);
    expect(auth.logins, 1);
  });

  testWidgets('the prompt uses the gate copy for its state', (tester) async {
    final auth = _ScopedAuth(granted: {'profile'});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(
          body: ScopeAccessPrompt(
            gate: _profileWrite,
            access: ScopeAccess.needsReconnect,
            auth: auth,
          ),
        ),
      ),
    );
    final l10n = LocalizationService();
    expect(find.text(l10n.translate('stacks_reconnect_body')), findsOneWidget);
    expect(find.byIcon(Icons.key_rounded), findsOneWidget);
  });
}
