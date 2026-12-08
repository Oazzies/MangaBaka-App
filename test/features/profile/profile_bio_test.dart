import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio.dart';

import '../../support/profile_header_harness.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(setUpProfileHeader);
  tearDown(resetServiceLocator);

  String more() => LocalizationService().translate('show_more');
  String less() => LocalizationService().translate('show_less');
  double height(WidgetTester tester) =>
      tester.getSize(find.byType(ProfileBio)).height;

  testWidgets('a short bio that wraps tall still collapses', (tester) async {
    final bio = List.filled(27, 'Wrapping.').join(' ');
    expect(bio.length, lessThan(280));
    await pumpProfileHeader(tester, ProfileBio(bio: bio), width: 160);
    expect(find.text(more()).hitTestable(), findsOneWidget);
    expect(height(tester), lessThan(ProfileBio.collapsedHeight + 48));
  });

  testWidgets('a long bio that fits a wide column shows no toggle', (
    tester,
  ) async {
    final wide = List.filled(50, 'Fits.').join(' ');
    expect(wide.length, greaterThan(280));
    await pumpProfileHeader(tester, ProfileBio(bio: wide), width: 1000);
    expect(height(tester), lessThan(ProfileBio.collapsedHeight));
    expect(find.text(more()).hitTestable(), findsNothing);
  });

  testWidgets('show more opens the whole bio and show less closes it', (
    tester,
  ) async {
    final bio = List.filled(10, 'A paragraph.').join('\n\n');
    await pumpProfileHeader(tester, ProfileBio(bio: bio));
    final collapsed = height(tester);

    await tester.tap(find.text(more()).hitTestable());
    await tester.pump();
    expect(height(tester), greaterThan(collapsed));
    expect(find.text(less()), findsOneWidget);

    await tester.tap(find.text(less()));
    await tester.pump();
    expect(height(tester), collapsed);
  });

  testWidgets('a bio image is decoded at the column width', (tester) async {
    await pumpProfileHeader(
      tester,
      const ProfileBio(bio: 'Hi ![my shelf](https://example.com/shelf.png)'),
      width: 390,
    );
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.imageUrl, 'https://example.com/shelf.png');
    final dpr = tester.view.devicePixelRatio;
    expect(image.memCacheWidth, isNotNull);
    expect(image.memCacheWidth!, lessThanOrEqualTo((480 * dpr).ceil() + 64));
  });

  testWidgets('a bio image from anywhere but the web shows its alt text', (
    tester,
  ) async {
    await pumpProfileHeader(
      tester,
      const ProfileBio(
        bio:
            '![local](file:///etc/hosts) ![bundled](assets/images/logo.png) '
            '![inline](data:image/png;base64,AAAA)',
      ),
    );
    expect(find.byType(Image), findsNothing);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('local'), findsOneWidget);
  });
}
