import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_screen.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_widgets.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';

import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

class _Backend extends FakeBackend {
  bool Function(Uri) failing = (_) => true;

  @override
  (int, Object?) respond(Uri uri) {
    final answer = super.respond(uri);
    return failing(uri) ? (500, {'status': 500, 'message': 'down'}) : answer;
  }
}

void main() {
  late _Backend backend;
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    HttpOverrides.global = backend = _Backend();
  });
  tearDown(tearDownEnvironment);

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    required bool desktop,
  }) async {
    DesktopLayout.debugOverride = desktop;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = desktop ? const Size(1400, 900) : const Size(412, 892);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: desktop),
        home: home,
      ),
    );
    await settle(tester);
    await settle(tester);
  }

  Finder button(String label) => find.byWidgetPredicate(
    (w) => w is Text && w.data?.toLowerCase() == label.toLowerCase(),
  );

  int filled(WidgetTester tester) => [
    ...tester
        .widgetList<HomeRail>(find.byType(HomeRail, skipOffstage: false))
        .map((r) => r.series),
    ...tester
        .widgetList<DesktopHomeRail>(
          find.byType(DesktopHomeRail, skipOffstage: false),
        )
        .map((r) => r.series),
  ].where((series) => series.isNotEmpty).length;

  for (final (name, home, desktop) in [
    ('phone', const HomeScreen() as Widget, false),
    ('desktop', const Material(child: DesktopHomeScreen()), true),
  ]) {
    testWidgets('$name: Home loads what failed once the service is back', (
      tester,
    ) async {
      await show(tester, home, desktop: desktop);
      final health = getIt<BackendHealthService>();
      expect(health.isDown, isTrue);
      expect(find.text('Failed to load data'), findsWidgets);
      expect(find.text('No results found'), findsNothing);
      expect(filled(tester), 0);

      backend.failing = (_) => false;
      health.reportSuccess();
      await settle(tester);
      await settle(tester);
      expect(find.text('Failed to load data'), findsNothing);
      expect(filled(tester), greaterThan(0));
      await disposeApp(tester);
    });

    testWidgets('$name: Trending that failed alone has a Retry', (
      tester,
    ) async {
      backend.failing = (uri) =>
          uri.queryParameters['sort_by'] == 'trending_7d';
      await show(tester, home, desktop: desktop);
      expect(getIt<BackendHealthService>().isDown, isFalse);
      expect(find.text('Failed to load data'), findsOneWidget);

      backend.failing = (_) => false;
      await tester.tap(button('Retry'));
      await settle(tester);
      expect(find.text('Failed to load data'), findsNothing);
      expect(find.text('No results found'), findsNothing);
      await disposeApp(tester);
    });
  }
}
