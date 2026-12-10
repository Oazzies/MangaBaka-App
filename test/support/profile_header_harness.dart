import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_fixtures.dart';

Future<void> setUpProfileHeader() async {
  SharedPreferences.setMockInitialValues({});
  SettingsManager.resetForTesting();
  await SettingsManager().init();
  await resetServiceLocator();
  getIt.registerSingleton<LoggingService>(LoggingService());
  LocalizationService.resetForTesting();
  await LocalizationService().init();
}

List<ProfileBadge> earnedBadges({int repeat = 1}) {
  final earned = EarnedBadge.listFromJson(earnedBadgesJson());
  return ProfileBadge.resolve(
    [for (var i = 0; i < repeat; i++) ...earned],
    [
      for (final d in badgeCatalogResponse()['data'] as List)
        BadgeDefinition.fromJson(d as Map<String, dynamic>)!,
    ],
  );
}

/// [viewport] is the whole window; the header gets [width] of it, in a scrolling page.
Future<void> pumpProfileHeader(
  WidgetTester tester,
  Widget header, {
  double width = 390,
  Size? viewport,
  bool dark = true,
}) async {
  if (viewport != null) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.reset);
  }
  final palette = dark ? inkPalette : ThemePresets.fallback.light!;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(palette, showTooltips: true),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Center(
            child: SizedBox(width: width, child: header),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}
