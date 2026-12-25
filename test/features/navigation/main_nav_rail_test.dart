import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/navigation/widgets/main_nav_rail.dart';

import '../../support/test_app.dart';

// A phone on its side: about 411 dp tall, less the status bar.
const _shortLandscape = Size(900, 380);

void main() {
  setUp(() async {
    await setUpEnvironment(const Environment());
    await SettingsManager().setDefaultStartPage(AppStartPage.browse);
    DesktopLayout.debugOverride = false;
  });

  tearDown(tearDownEnvironment);

  Future<void> pumpShortLandscape(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = _shortLandscape;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: MainScreen()));
    await settle(tester);
  }

  final rail = find.byType(MainNavRail);

  testWidgets('the rail fits a short landscape phone without overflowing', (
    tester,
  ) async {
    await pumpShortLandscape(tester);

    expect(rail, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings stays reachable on a short landscape phone', (
    tester,
  ) async {
    await pumpShortLandscape(tester);

    final settings = find.descendant(
      of: rail,
      matching: find.byIcon(Icons.settings_outlined),
    );
    expect(settings.hitTestable(), findsOneWidget);
  });

  testWidgets('every destination is in sight on a short landscape phone', (
    tester,
  ) async {
    await pumpShortLandscape(tester);

    for (final destination in navDestinations(LocalizationService())) {
      final icons = find.descendant(
        of: rail,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              (w.icon == destination.icon ||
                  w.icon == destination.selectedIcon),
        ),
      );
      expect(icons.hitTestable(), findsOneWidget, reason: destination.label);
    }
  });

  testWidgets('the logo gives its room up only when the rail is short', (
    tester,
  ) async {
    final logo = find.descendant(of: rail, matching: find.byType(Image));

    await pumpShortLandscape(tester);
    expect(logo, findsNothing);

    tester.view.physicalSize = const Size(900, 600);
    await settle(tester);
    expect(logo, findsOneWidget);
  });

  for (final (position, padding) in const [
    (LandscapeAppBarPosition.left, FakeViewPadding(left: 52, right: 48)),
    (LandscapeAppBarPosition.right, FakeViewPadding(left: 48, right: 52)),
  ]) {
    testWidgets('the ${position.name} rail clears the screen edge it sits on', (
      tester,
    ) async {
      await SettingsManager().setLandscapeAppBarPosition(position);
      tester.view.padding = padding;
      tester.view.viewPadding = padding;
      await pumpShortLandscape(tester);

      final isLeft = position == LandscapeAppBarPosition.left;
      final railBox = tester.getRect(rail);
      final usable = isLeft
          ? Rect.fromLTRB(52, railBox.top, railBox.right, railBox.bottom)
          : Rect.fromLTRB(railBox.left, railBox.top, 900 - 52, railBox.bottom);
      expect(usable.width, 88);

      final icons = find.descendant(of: rail, matching: find.byType(Icon));
      expect(icons, findsNWidgets(6));
      for (final icon in icons.evaluate()) {
        final center = tester.getCenter(find.byWidget(icon.widget));
        expect(center.dx, moreOrLessEquals(usable.center.dx));
      }

      final content = MediaQuery.paddingOf(
        tester.element(find.byType(BrowseScreen)),
      );
      expect(content.left, isLeft ? 0 : 48);
      expect(content.right, isLeft ? 48 : 0);
    });
  }
}
