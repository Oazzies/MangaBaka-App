import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_banner_slot.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/profile_statistics_section.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const ProfileScreen(),
      ),
    );
    await settle(tester);
  }

  group('signed in', () {
    setUp(() => setUpEnvironment(const Environment()));

    for (final size in [const Size(390, 844), const Size(844, 390)]) {
      testWidgets('the header sits above the statistics at $size', (
        tester,
      ) async {
        await pump(tester, size);

        expect(find.byType(ProfileHeader), findsOneWidget);
        expect(find.byType(ProfileBio), findsOneWidget);
        final banner = tester.getRect(find.byType(ProfileBannerSlot));
        expect(banner.width / banner.height, closeTo(4, 0.01));
        expect(
          banner.top,
          lessThan(tester.getTopLeft(find.byType(ProfileStatisticsSection)).dy),
        );
        expect(tester.takeException(), isNull);
        await disposeApp(tester);
      });
    }

    testWidgets('the header opens your public profile', (tester) async {
      await pump(tester, const Size(390, 844));
      await tester.tap(find.text('VIEW PUBLIC PROFILE'));
      await settle(tester);
      expect(find.byType(PublicProfileScreen), findsOneWidget);
      expect(
        tester
            .widget<PublicProfileScreen>(find.byType(PublicProfileScreen))
            .username,
        isNull,
      );
      await disposeApp(tester);
    });
  });

  group('signed out', () {
    setUp(() => setUpEnvironment(const Environment(signedIn: false)));

    testWidgets('shows no header', (tester) async {
      await pump(tester, const Size(390, 844));
      expect(find.byType(ProfileHeader), findsNothing);
      await disposeApp(tester);
    });
  });
}
