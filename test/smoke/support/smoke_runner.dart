import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_window_frame.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

import '../../support/test_app.dart';
import 'error_capture.dart';
import 'form_factors.dart';
import 'smoke_routes.dart';

/// Clean at every form factor, so a pushed route's errors are its own.
const _pushHostTab = 4;

Widget _app() => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.build(inkPalette, showTooltips: true),
  builder: (context, child) => DesktopLayoutScope(
    child: DesktopWindowFrame(child: AppShortcuts(child: child!)),
  ),
  home: smokeShell(),
);

/// Opens [route] at [factor] and returns every error it reported, overflows included.
///
/// Bounded pumps only: shimmers repeat forever, so a settle would never return.
Future<List<FlutterErrorDetails>> runSmoke(
  WidgetTester tester,
  SmokeRoute route,
  FormFactor factor,
) async {
  final errors = captureFlutterErrors();
  factor.apply(tester);
  addTearDown(() => FormFactor.reset(tester));

  await tester.pumpWidget(_app());
  await settle(tester);

  MainScreen.setTabIndex(route.tab ?? _pushHostTab);
  final build = route.build;
  if (build != null) {
    await settle(tester);
    final host = factor.layout == SmokeLayout.desktop
        ? DesktopProfileScreen
        : ProfileScreen;
    // Pushed from inside the content area, as a tap on a card would.
    Navigator.of(
      tester.element(find.byType(host)),
    ).push(MaterialPageRoute<void>(builder: (_) => build()));
  }
  await settle(tester);
  await tester.pump(const Duration(seconds: 1));

  if (find.byType(route.screen).evaluate().isEmpty) {
    errors.add(
      FlutterErrorDetails(
        exception: StateError('${route.name} never appeared on screen'),
      ),
    );
  }
  await disposeApp(tester);
  final uncaught = tester.takeException();
  if (uncaught != null) errors.add(FlutterErrorDetails(exception: uncaught));
  return errors;
}
