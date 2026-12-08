import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';

import '../../support/profile_fixtures.dart';

void main() {
  group('PublicProfile', () {
    test('parses the live header, layout mode and raw blocks', () {
      final p = PublicProfile.fromJson(
        publicProfileResponse(banner: seriesBannerJson())['data'],
      );
      expect(p.user.username, 'Jippi');
      expect(p.user.shownName, 'Jippi');
      expect(p.user.avatarUrl, endsWith('.webp'));
      expect(p.layoutMode, ProfileLayoutMode.custom);
      expect(p.blocks.map((b) => b['key']), ['split', 'activity_heatmap']);
      expect(p.details.bio, startsWith('Hello!'));
      expect(p.details.links, ['https://expressional.social/@jippi']);
      expect(
        p.details.bannerFrame,
        const ProfileBannerFrame(x: 50, y: 73, zoom: 80),
      );

      final banner = p.details.banner!;
      expect(banner.source, ProfileBannerSource.series);
      expect(banner.imageId, 138501);
      expect(banner.seriesId, 222);
      expect(banner.contentRating, 'safe');
      expect((banner.width, banner.height), (1737, 2475));
      expect(banner.croppedUrl, startsWith('https://wsrv.nl/?url='));
      expect(banner.series!.id, 222);
      expect(
        banner.series!.titles.display(TitleLanguage.defaultLang),
        'The Apothecary Diaries',
      );
    });

    test('a missing layout mode is dynamic and a null display name falls '
        'back to the username', () {
      final data = publicProfileResponse()['data'] as Map<String, dynamic>;
      data.remove('layout_mode');
      (data['user'] as Map)['display_name'] = null;
      final p = PublicProfile.fromJson(data);
      expect(p.layoutMode, ProfileLayoutMode.dynamic);
      expect(p.user.shownName, 'Jippi');
      expect(p.details.banner, isNull);
    });

    test('a body without a user is malformed', () {
      expect(() => PublicProfile.fromJson(const {}), throwsFormatException);
    });
  });

  group('ProfileBanner', () {
    test('an upload has no rating and every preference allows it', () {
      final banner = ProfileBanner.fromJson(uploadBannerJson())!;
      expect(banner.source, ProfileBannerSource.upload);
      expect(banner.contentRating, isNull);
      expect(banner.series, isNull);
      expect(banner.allowedBy(const ['safe']), isTrue);
    });

    test('a catalog banner is allowed only by a preference holding its '
        'rating; no preference allows all', () {
      final banner = ProfileBanner.fromJson(
        seriesBannerJson(rating: 'erotica'),
      )!;
      expect(banner.allowedBy(const ['safe', 'suggestive']), isFalse);
      expect(banner.allowedBy(const ['safe', 'erotica']), isTrue);
      expect(banner.allowedBy(const []), isTrue);
    });

    test('an unknown source or no url is no banner', () {
      expect(ProfileBanner.fromJson(null), isNull);
      expect(
        ProfileBanner.fromJson({...uploadBannerJson(), 'source': 'video'}),
        isNull,
      );
      expect(
        ProfileBanner.fromJson({...uploadBannerJson(), 'url': ''}),
        isNull,
      );
    });

    test('sizedUrl adds a width and format to the wsrv crop', () {
      final banner = ProfileBanner.fromJson(seriesBannerJson())!;
      expect(banner.sizedUrl(1024), endsWith('&we=&w=1024&output=webp'));
    });

    test('a frame missing from the body is centered', () {
      expect(ProfileBannerFrame.fromJson(null), ProfileBannerFrame.centered);
    });
  });

  group('badges', () {
    final catalog = [
      for (final d in badgeCatalogResponse()['data'] as List)
        BadgeDefinition.fromJson(d as Map<String, dynamic>)!,
    ];

    test('resolve matches tiers and drops badges the catalog lacks', () {
      final earned = EarnedBadge.listFromJson(earnedBadgesJson());
      expect(earned, hasLength(3));
      final badges = ProfileBadge.resolve(earned, catalog);
      expect(badges.map((b) => b.definition.badge), [
        'supporter_recurring',
        'supporter_one_off',
      ]);
      expect(badges.first.label, 'Monthly supporter');
      expect(badges.first.description, 'Supports MangaBaka every month');
    });

    test('a lapsed badge draws its lapsed art for the theme brightness', () {
      final badges = ProfileBadge.resolve(
        EarnedBadge.listFromJson(earnedBadgesJson()),
        catalog,
      );
      final lapsed = badges.first;
      expect(lapsed.lapsed, isTrue);
      expect(lapsed.imageFor(Brightness.dark), endsWith('/lapsed/dark.svg'));
      expect(lapsed.imageFor(Brightness.light), endsWith('/lapsed/light.svg'));
      expect(
        badges.last.imageFor(Brightness.dark),
        endsWith('/active/dark.svg'),
      );
    });

    test('earned badges ride on the /v1/my/profile parse and the cache', () {
      final profile = MbProfile.fromMeResponse({
        'data': {
          'id': 'u1',
          'role': 'user',
          'scopes': ['badges'],
          'badges': earnedBadgesJson(),
        },
      });
      expect(profile.badges, hasLength(3));
      final cached = MbProfile.fromJson(profile.toJson());
      expect(cached.badges.first.state, BadgeState.lapsed);
      expect(cached.badges.first.since, DateTime.utc(2026, 3));
      expect(
        MbProfile.fromJson(const {'id': 'u1', 'role': 'user'}).badges,
        isEmpty,
      );
    });
  });
}
