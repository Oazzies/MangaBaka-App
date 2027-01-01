import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

import '../../support/test_app.dart';
import 'fake_stack_service.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    final stacks = FakeStacksService();
    await getIt.unregister<StackService>();
    await getIt.unregister<StackStatusController>();
    getIt
      ..registerSingleton<StackService>(stacks)
      ..registerSingleton<StackStatusController>(
        StackStatusController(
          service: stacks,
          auth: getIt<ProfileAuthService>(),
        ),
      );
  });
  tearDown(tearDownEnvironment);

  // Not `settle`: in real time the covers would start to download.
  Future<void> tick(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final (name, part, page) in [
    ('stack', 'Stack 100', StackDetailScreen),
    ("stack's owner", 'by angelmastiff', PublicProfileScreen),
  ]) {
    testWidgets('the keyboard stays away after a look at a $name', (
      tester,
    ) async {
      DesktopLayout.debugOverride = false;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(412, 1400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: const StacksHubScreen(),
        ),
      );
      await tick(tester);
      await tester.tap(find.byType(EditableText));
      await tick(tester);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tapAt(
        tester.getTopLeft(find.textContaining(part, findRichText: true).first) +
            const Offset(6, 6),
      );
      await tick(tester);
      expect(find.byType(page), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tick(tester);
      expect(find.byType(page), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      await disposeApp(tester);
    });
  }
}
