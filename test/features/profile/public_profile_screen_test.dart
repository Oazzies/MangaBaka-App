import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/mb_toast.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_public_profile_page.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_unready_block.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';

import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

class _NoSuchUser extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) => uri.path.startsWith('/v2/users/')
      ? (404, {'status': 404, 'message': 'User not found'})
      : super.respond(uri);
}

class _FailsLater extends FakeBackend {
  bool fail = false;

  @override
  (int, Object?) respond(Uri uri) => fail && uri.path.startsWith('/v2/users/')
      ? (500, {'status': 500, 'message': 'Boom'})
      : super.respond(uri);
}

void main() {
  late FakeBackend backend;

  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, Widget home, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home,
      ),
    );
    await settle(tester);
  }

  testWidgets('a user page shows their header and blocks', (tester) async {
    await pump(
      tester,
      const PublicProfileScreen(username: 'Jippi'),
      const Size(390, 844),
    );
    expect(
      backend.requests.map((u) => u.path),
      contains('/v2/users/Jippi/profile'),
    );
    expect(find.byType(ProfileHeader), findsOneWidget);
    expect(find.text('JIPPI'), findsOneWidget);
    expect(find.text('AT A GLANCE'), findsOneWidget);
    expect(find.byType(ProfileUnreadyBlock), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('the stacks action opens the user\'s stacks', (tester) async {
    await pump(
      tester,
      const PublicProfileScreen(username: 'Jippi'),
      const Size(390, 844),
    );
    await tester.tap(find.text('STACKS'));
    await settle(tester);
    expect(find.byType(StacksListScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the activity rail opens that user\'s public feed', (
    tester,
  ) async {
    await pump(
      tester,
      const PublicProfileScreen(username: 'Jippi'),
      const Size(390, 844),
    );
    final viewAll = find.descendant(
      of: find.widgetWithText(Row, 'RECENT ACTIVITY'),
      matching: find.byIcon(Icons.arrow_forward_rounded),
    );
    await tester.ensureVisible(viewAll);
    await settle(tester);
    await tester.tap(viewAll);
    await settle(tester);
    final screen = tester.widget<ActivityScreen>(find.byType(ActivityScreen));
    expect(screen.username, 'Jippi');
    await disposeApp(tester);
  });

  testWidgets('your own page opens your own feed', (tester) async {
    await pump(tester, const PublicProfileScreen.mine(), const Size(390, 844));
    final viewAll = find.descendant(
      of: find.widgetWithText(Row, 'RECENT ACTIVITY'),
      matching: find.byIcon(Icons.arrow_forward_rounded),
    );
    await tester.ensureVisible(viewAll);
    await settle(tester);
    await tester.tap(viewAll);
    await settle(tester);
    final screen = tester.widget<ActivityScreen>(find.byType(ActivityScreen));
    expect(screen.username, isNull);
    expect(backend.requests.map((u) => u.path), contains('/v2/my/activity'));
    await disposeApp(tester);
  });

  testWidgets('a failed refresh keeps the page and says so', (tester) async {
    final failing = _FailsLater();
    HttpOverrides.global = failing;
    await pump(
      tester,
      const PublicProfileScreen(username: 'Jippi'),
      const Size(390, 844),
    );
    failing.fail = true;
    await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
    await settle(tester);
    expect(find.text('JIPPI'), findsOneWidget);
    expect(find.byType(MbToastCard), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('an unknown user is a message without a retry', (tester) async {
    HttpOverrides.global = _NoSuchUser();
    await pump(
      tester,
      const PublicProfileScreen(username: 'nobody'),
      const Size(390, 844),
    );
    expect(find.text("There's no user with this name"), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(ProfileHeader), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('your own page shows blocks visitors do not see yet', (
    tester,
  ) async {
    await pump(tester, const PublicProfileScreen.mine(), const Size(390, 844));
    expect(
      backend.requests.map((u) => u.path),
      containsAll(['/v2/my/profile', '/v2/my/profile/blocks']),
    );
    await tester.scrollUntilVisible(
      find.text('Add a few more series to show this.'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ProfileUnreadyBlock), findsWidgets);
    await disposeApp(tester);
  });

  testWidgets('on desktop the page has carousels and no overflow', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    await pump(
      tester,
      const Scaffold(body: PublicProfileScreen(username: 'Jippi')),
      const Size(1000, 700),
    );
    expect(find.byType(DesktopPublicProfilePage), findsOneWidget);
    expect(find.byType(DesktopCarousel), findsWidgets);
    expect(tester.takeException(), isNull);
    await disposeApp(tester);
  });

  testWidgets('the desktop profile opens your public profile page', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    await pump(
      tester,
      const Scaffold(body: DesktopProfileScreen()),
      const Size(1280, 800),
    );
    await tester.tap(find.text('VIEW PUBLIC PROFILE'));
    await settle(tester);
    expect(find.byType(DesktopPublicProfilePage), findsOneWidget);
    expect(
      backend.requests.map((u) => u.path),
      contains('/v2/my/profile/blocks'),
    );
    await disposeApp(tester);
  });
}
