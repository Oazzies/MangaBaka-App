import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';

import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('an app nobody touches only draws the banner', (tester) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: MainScreen(),
      ),
    );
    MainScreen.setTabIndex(NavTabs.library);
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }

    var frames = 0;
    for (var i = 0; i < 300; i++) {
      if (tester.binding.hasScheduledFrame) frames++;
      await tester.pump(const Duration(milliseconds: 16));
    }

    // One turn of Home's banner takes 33 of them.
    expect(frames, lessThan(40));
    await disposeApp(tester);
  });
}
