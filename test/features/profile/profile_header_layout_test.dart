import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_avatar.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_badge_icon.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_banner_slot.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';

import '../../support/profile_header_harness.dart';

const _user = ProfileUser(username: 'jippi', displayName: 'Jippi');

void main() {
  setUp(setUpProfileHeader);
  tearDown(resetServiceLocator);

  testWidgets('a dozen badges wrap under the name on a narrow phone', (
    tester,
  ) async {
    final badges = earnedBadges(repeat: 6);
    expect(badges, hasLength(12));
    await pumpProfileHeader(
      tester,
      ProfileHeader(user: _user, badges: badges),
      width: 320,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(ProfileBadgeIcon), findsNWidgets(12));
    final header = tester.getRect(find.byType(ProfileHeader));
    for (final icon in find.byType(ProfileBadgeIcon).evaluate()) {
      final rect = tester.getRect(find.byWidget(icon.widget));
      expect(rect.right, lessThanOrEqualTo(header.right));
    }
  });

  Rect banner(WidgetTester tester) =>
      tester.getRect(find.byType(ProfileBannerSlot));
  double avatar(WidgetTester tester) =>
      tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).size;

  testWidgets(
    'a phone on its side keeps the banner short and the header compact',
    (tester) async {
      await pumpProfileHeader(
        tester,
        const ProfileHeader(user: _user),
        width: 812,
        viewport: const Size(844, 390),
      );
      expect(banner(tester).width, 812);
      expect(banner(tester).height, closeTo(390 * 0.3, 0.01));
      expect(avatar(tester), 76);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an upright phone keeps the 4:1 banner', (tester) async {
    await pumpProfileHeader(
      tester,
      const ProfileHeader(user: _user),
      width: 358,
      viewport: const Size(390, 844),
    );
    expect(banner(tester).width / banner(tester).height, closeTo(4, 0.01));
    expect(avatar(tester), 76);
  });

  testWidgets('a desktop window keeps the 4:1 banner and the roomy header', (
    tester,
  ) async {
    await pumpProfileHeader(
      tester,
      const ProfileHeader(user: _user, cardRadius: 16),
      width: 700,
      viewport: const Size(1000, 700),
    );
    expect(banner(tester).width / banner(tester).height, closeTo(4, 0.01));
    expect(avatar(tester), 104);
  });
}
