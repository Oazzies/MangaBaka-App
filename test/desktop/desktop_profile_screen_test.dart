import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/features/stacks/widgets/my_stacks_entry_card.dart';

import '../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('crossing the sidebar width keeps the main column mounted', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const Scaffold(body: DesktopProfileScreen()),
      ),
    );
    await settle(tester);

    final stacks = tester.state(find.byType(MyStacksEntryCard));
    final carousel = tester.state(find.byType(DesktopCarousel).first);

    tester.view.physicalSize = const Size(1040, 900);
    await settle(tester);

    expect(
      identical(tester.state(find.byType(MyStacksEntryCard)), stacks),
      isTrue,
    );
    expect(
      identical(
        tester.state(find.byType(DesktopCarousel, skipOffstage: false).first),
        carousel,
      ),
      isTrue,
    );
    await disposeApp(tester);
  });
}
