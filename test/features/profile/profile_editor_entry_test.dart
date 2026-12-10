import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_edit_gate.dart';

import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

/// Signed in on a grant from before profile editing existed.
class _OldGrant extends ChangeNotifier with Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => true;

  @override
  bool hasScopes(Iterable<String> required) => false;
}

void main() {
  late FakeBackend backend;
  final l10n = LocalizationService();

  setUpAll(loadAppFonts);
  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home,
      ),
    );
    await settle(tester);
  }

  testWidgets('your profile offers Edit profile, which opens the editor', (
    tester,
  ) async {
    await pump(tester, const ProfileScreen());
    await tester.tap(find.text(l10n.translate('profile_edit').toUpperCase()));
    await settle(tester);
    expect(find.byType(ProfileEditorScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('an old grant is asked to sign in again only on the edit tap', (
    tester,
  ) async {
    final auth = _OldGrant();
    await pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => ProfileEditorScreen.openGated(context, auth),
            child: const Text('edit'),
          ),
        ),
      ),
    );
    final title = find.text(
      l10n.translate(profileEditScopeGate.reconnectTitleKey),
    );
    expect(title, findsNothing);

    await tester.tap(find.text('edit'));
    await settle(tester);
    expect(title, findsOneWidget);
    await tester.tap(find.text(l10n.translate('cancel')));
    await settle(tester);
    expect(find.byType(ProfileEditorScreen), findsNothing);
    expect(
      backend.requests.map((u) => u.path),
      isNot(contains('/v2/my/profile/blocks')),
    );
    await disposeApp(tester);
  });
}
