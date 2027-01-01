import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/activity/desktop_activity_page.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_recent_activity.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_tile.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/activity/widgets/recent_activity_section.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';

import '../../support/activity_fixtures.dart';
import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

class _RatedBackend extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) {
    final (status, body) = super.respond(uri);
    if (!uri.path.endsWith('/activity')) return (status, body);
    final json = body! as Map<String, dynamic>;
    return (
      status,
      {
        ...json,
        'data': [
          ActivityFixtures.seriesCard(
            7900,
            title: 'Rated Series',
            contentRating: 'erotica',
          ),
          ...json['data'] as List,
        ],
      },
    );
  }
}

class _NoSuchUser extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) => uri.path.startsWith('/v2/users/')
      ? (404, {'status': 404, 'message': 'User not found'})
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

  /// Without the profile asking in January and February whether there is a year to look back on.
  Iterable<Uri> activityCalls() => backend.requests.where(
    (u) =>
        u.path == '/v2/my/activity' &&
        !u.queryParameters.containsKey('event_type'),
  );

  testWidgets('the feed pages by scrolling and keeps what it showed', (
    tester,
  ) async {
    await pump(tester, const ActivityScreen(), const Size(390, 844));
    expect(find.text('Added 412 series'), findsOneWidget);
    expect(
      activityCalls().first.queryParameters.containsKey('cursor'),
      isFalse,
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -6000));
    await settle(tester);
    expect(activityCalls().map((u) => u.queryParameters['cursor']), [
      null,
      'c2',
    ]);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -6000));
    await settle(tester);
    expect(find.text('Activity Series 51'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Added 412 series'),
      find.byType(CustomScrollView),
      const Offset(0, 300),
    );
    await settle(tester);
    expect(activityCalls(), hasLength(2));
    await disposeApp(tester);
  });

  testWidgets('a username reads that user\'s public feed', (tester) async {
    await pump(
      tester,
      const ActivityScreen(username: 'Jippi'),
      const Size(390, 844),
    );
    expect(find.text('Added 412 series'), findsOneWidget);
    expect(activityCalls(), isEmpty);
    expect(
      backend.requests.map((u) => u.path),
      contains('/v2/users/Jippi/activity'),
    );
    expect(find.text('ACTIVITY BY JIPPI'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('someone else\'s feed on desktop names them', (tester) async {
    DesktopLayout.debugOverride = true;
    await pump(
      tester,
      const Scaffold(body: ActivityScreen(username: 'Jippi')),
      const Size(1280, 800),
    );
    expect(find.byType(DesktopActivityPage), findsOneWidget);
    expect(find.text('ACTIVITY BY JIPPI'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the feed of a user who does not exist says so', (tester) async {
    HttpOverrides.global = _NoSuchUser();
    await pump(
      tester,
      const ActivityScreen(username: 'nobody'),
      const Size(390, 844),
    );
    expect(find.text('Added 412 series'), findsNothing);
    expect(
      find.text(LocalizationService().translate('error_not_found')),
      findsOneWidget,
    );
    expect(find.textContaining('User not found'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('the own feed asks for every rating and hides the excluded', (
    tester,
  ) async {
    backend = _RatedBackend();
    HttpOverrides.global = backend;
    await pump(tester, const ActivityScreen(), const Size(390, 844));
    expect(
      activityCalls().first.queryParameters.containsKey('not_content_rating'),
      isFalse,
    );
    expect(find.text('Added 412 series'), findsOneWidget);
    expect(find.text('Rated Series'), findsNothing);
    expect(find.text('Activity Series 0'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('on desktop the feed is a page with a header', (tester) async {
    DesktopLayout.debugOverride = true;
    await pump(
      tester,
      const Scaffold(body: ActivityScreen()),
      const Size(1280, 800),
    );
    expect(find.byType(DesktopActivityPage), findsOneWidget);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.byType(ActivityCardTile), findsWidgets);
    await disposeApp(tester);
  });

  testWidgets('the profile rail opens the full feed', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: ListView(
          children: [RecentActivitySection(service: getIt<ActivityService>())],
        ),
      ),
      const Size(390, 844),
    );
    expect(find.byType(ActivityRailTile), findsWidgets);
    expect(activityCalls().single.queryParameters['limit'], '16');

    await tester.tap(
      find.descendant(
        of: find.byType(RecentActivitySection),
        matching: find.byIcon(Icons.arrow_forward_rounded),
      ),
    );
    await settle(tester);
    expect(find.byType(ActivityScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the desktop profile row opens the feed page', (tester) async {
    DesktopLayout.debugOverride = true;
    final controller = recentActivityController(getIt<ActivityService>());
    addTearDown(controller.dispose);
    unawaited(controller.refresh());
    await pump(
      tester,
      Scaffold(
        body: ListView(
          children: [DesktopRecentActivity(controller: controller)],
        ),
      ),
      const Size(1280, 800),
    );
    expect(find.byType(ActivityRailTile), findsWidgets);
    await tester.tap(find.byType(DesktopPillButton));
    await settle(tester);
    expect(find.byType(DesktopActivityPage), findsOneWidget);
    final before = activityCalls().length;

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);
    expect(activityCalls(), hasLength(before + 1));
    expect(find.byType(ActivityRailTile), findsWidgets);
    await disposeApp(tester);
  });

  testWidgets('the phone rail reloads after a sync and after the feed', (
    tester,
  ) async {
    await pump(tester, const ProfileScreen(), const Size(600, 1000));
    await tester.ensureVisible(find.byType(RecentActivitySection));
    await settle(tester);
    expect(activityCalls(), hasLength(1));

    final sync = getIt<LibraryService>().syncStatus;
    sync.value = sync.value.copyWith(isSyncing: true);
    await tester.pump();
    sync.value = sync.value.copyWith(isSyncing: false);
    await settle(tester);
    expect(activityCalls(), hasLength(2));
    expect(find.byType(ActivityRailTile), findsWidgets);

    await tester.tap(
      find.descendant(
        of: find.byType(RecentActivitySection),
        matching: find.byIcon(Icons.arrow_forward_rounded),
      ),
    );
    await settle(tester);
    expect(find.byType(ActivityScreen), findsOneWidget);
    final before = activityCalls().length;
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);
    expect(activityCalls(), hasLength(before + 1));
    expect(find.byType(ActivityRailTile), findsWidgets);
    await disposeApp(tester);
  });
}
