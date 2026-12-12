import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_block_config_form.dart';

import '../../support/profile_catalog_fixtures.dart';
import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> open(WidgetTester tester, String key, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showProfileBlockConfigForm(
              context,
              type: ProfileBlockType.tryParse(
                ProfileCatalogFixtures.type(key),
              )!,
              config: const {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a form with a body is a page on a phone in landscape', (
    tester,
  ) async {
    await open(tester, 'text', const Size(844, 390));
    expect(find.byType(AdaptiveFormPage), findsOneWidget);
  });

  testWidgets('a short form is a dialog on a phone in landscape', (
    tester,
  ) async {
    await open(tester, 'activity_feed', const Size(844, 390));
    expect(find.byType(AdaptiveFormPage), findsNothing);
    expect(find.byType(ProfileBlockConfigForm), findsOneWidget);
  });

  testWidgets('a form with a body is a dialog on desktop', (tester) async {
    DesktopLayout.debugOverride = true;
    await open(tester, 'text', const Size(1280, 800));
    expect(find.byType(AdaptiveFormPage), findsNothing);
    expect(find.byType(ProfileBlockConfigForm), findsOneWidget);
  });
}
