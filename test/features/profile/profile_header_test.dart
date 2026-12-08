import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_banner_slot.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/profile_fixtures.dart';

const _user = ProfileUser(
  username: 'jippi',
  displayName: 'Jippi',
  avatarUrl: null,
);

List<ProfileBadge> _badges() =>
    ProfileBadge.resolve(EarnedBadge.listFromJson(earnedBadgesJson()), [
      for (final d in badgeCatalogResponse()['data'] as List)
        BadgeDefinition.fromJson(d as Map<String, dynamic>)!,
    ]);

ProfileDetails _details({String rating = 'safe', String? bio}) =>
    ProfileDetails.fromJson(
      profileJson(
        banner: seriesBannerJson(rating: rating),
        bio: bio,
      ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    LocalizationService.resetForTesting();
    await LocalizationService().init();
  });

  tearDown(resetServiceLocator);

  Future<void> pump(
    WidgetTester tester,
    Widget header, {
    double width = 390,
    bool dark = true,
  }) async {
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

  final bannerImage = find.descendant(
    of: find.byType(ProfileBannerSlot),
    matching: find.byType(CachedNetworkImage),
  );

  Size bannerSize(WidgetTester tester) =>
      tester.getSize(find.byType(ProfileBannerSlot));

  testWidgets('the banner slot is 4:1 while loading, loaded or filtered out', (
    tester,
  ) async {
    await pump(tester, const ProfileHeader(user: _user));
    final loading = bannerSize(tester);
    expect(loading.width / loading.height, 4);
    expect(bannerImage, findsNothing);

    await pump(tester, ProfileHeader(user: _user, details: _details()));
    expect(bannerSize(tester), loading);
    expect(bannerImage, findsOneWidget);

    await SettingsManager().setContentPreferences(['safe']);
    await pump(
      tester,
      ProfileHeader(
        user: _user,
        details: _details(rating: 'pornographic'),
      ),
    );
    expect(bannerSize(tester), loading);
    expect(bannerImage, findsNothing);
  });

  testWidgets('a banner asks wsrv for the width it is drawn at', (
    tester,
  ) async {
    await pump(tester, ProfileHeader(user: _user, details: _details()));
    final image = tester.widget<CachedNetworkImage>(bannerImage);
    expect(image.imageUrl, contains('&output=webp'));
    expect(image.imageUrl, matches(RegExp(r'&w=\d+&')));
  });

  testWidgets('badges draw the art for the theme brightness and the state', (
    tester,
  ) async {
    String art(int i) =>
        (tester
                    .widgetList<SvgPicture>(find.byType(SvgPicture))
                    .elementAt(i)
                    .bytesLoader
                as SvgNetworkLoader)
            .url;

    await pump(tester, ProfileHeader(user: _user, badges: _badges()));
    expect(art(0), endsWith('/lapsed/dark.svg'));
    expect(art(1), endsWith('/active/dark.svg'));

    await pump(
      tester,
      ProfileHeader(user: _user, badges: _badges()),
      dark: false,
    );
    expect(art(0), endsWith('/lapsed/light.svg'));
  });

  testWidgets('a badge explains itself in a tooltip', (tester) async {
    await pump(tester, ProfileHeader(user: _user, badges: _badges()));
    final tip = tester.widget<Tooltip>(find.byType(Tooltip).first);
    expect(tip.richMessage!.toPlainText(), contains('Monthly supporter'));
    expect(
      tip.richMessage!.toPlainText(),
      contains('Supports MangaBaka every month'),
    );
  });

  testWidgets('a long bio collapses behind show more', (tester) async {
    final long = List.filled(12, 'A line of the bio.').join('\n\n');
    await pump(
      tester,
      ProfileHeader(
        user: _user,
        details: _details(bio: long),
      ),
    );
    final l10n = LocalizationService();
    final collapsed = tester.getSize(find.byType(ProfileHeader)).height;
    await tester.tap(find.text(l10n.translate('show_more')));
    await tester.pump();
    expect(find.text(l10n.translate('show_less')), findsOneWidget);
    expect(
      tester.getSize(find.byType(ProfileHeader)).height,
      greaterThan(collapsed),
    );
  });

  testWidgets('links show as chips', (tester) async {
    await pump(tester, ProfileHeader(user: _user, details: _details()));
    expect(find.byType(HoverableLinkChip), findsOneWidget);
  });

  testWidgets('a long name with badges and actions fits a phone and a card', (
    tester,
  ) async {
    const longUser = ProfileUser(
      username: 'someone_with_a_really_long_username_indeed',
      displayName: 'Somebody With A Remarkably Long Display Name',
    );
    for (final width in [320.0, 1000.0]) {
      await pump(
        tester,
        ProfileHeader(
          user: longUser,
          details: _details(),
          badges: _badges(),
          role: 'moderator',
          cardRadius: 16,
          actions: FilledButton(onPressed: () {}, child: const Icon(Icons.add)),
        ),
        width: width,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
