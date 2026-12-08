import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_badge_icon.dart';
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
}
