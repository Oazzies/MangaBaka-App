import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_recent_activity.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/my_stacks_entry_card.dart';

import '../support/fake_backend.dart';
import '../support/test_app.dart';

void main() {
  late FakeBackend backend;

  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  int activityCalls() =>
      backend.requests
          .where(
            (u) =>
                u.path == '/v2/my/activity' &&
                !u.queryParameters.containsKey('event_type'),
          )
          .length;

  Future<void> pumpProfile(WidgetTester tester, Size size) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const Scaffold(body: DesktopProfileScreen()),
      ),
    );
    await settle(tester);
  }

  Finder mainColumn() => find.byType(Scrollable).first;

  // The header with its banner and bio pushes the rail below the fold.
  Future<void> scrollToRail(WidgetTester tester, double step) async {
    await tester.scrollUntilVisible(
      find.byType(DesktopRecentActivity),
      step,
      scrollable: mainColumn(),
    );
    expect(find.byType(ActivityRailTile), findsWidgets);
  }

  testWidgets('recent activity is not fetched again when scrolled back', (
    tester,
  ) async {
    await pumpProfile(tester, const Size(1040, 700));
    await scrollToRail(tester, 300);
    expect(activityCalls(), 1);

    await tester.drag(mainColumn(), const Offset(0, -3000));
    await settle(tester);
    expect(
      find.byType(DesktopRecentActivity, skipOffstage: false),
      findsNothing,
    );
    await scrollToRail(tester, -300);
    await settle(tester);
    expect(activityCalls(), 1);
    await disposeApp(tester);
  });

  testWidgets('a finished sync reloads recent activity', (tester) async {
    await pumpProfile(tester, const Size(1400, 900));
    expect(activityCalls(), 1);
    final sync = getIt<LibraryService>().syncStatus;
    sync.value = sync.value.copyWith(isSyncing: true);
    await tester.pump();
    sync.value = sync.value.copyWith(isSyncing: false);
    await settle(tester);
    expect(activityCalls(), 2);
    await scrollToRail(tester, 300);
    await disposeApp(tester);
  });

  testWidgets('crossing the sidebar width keeps the main column mounted', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const Scaffold(body: DesktopProfileScreen()),
      ),
    );
    await settle(tester);

    final stacks = tester.state(find.byType(MyStacksEntryCard));
    final carousel = tester.state(find.byType(DesktopCarousel).first);

    tester.view.physicalSize = const Size(1040, 900);
    await settle(tester);

    expect(
      identical(tester.state(find.byType(MyStacksEntryCard)), stacks),
      isTrue,
    );
    expect(
      identical(
        tester.state(find.byType(DesktopCarousel, skipOffstage: false).first),
        carousel,
      ),
      isTrue,
    );
    await disposeApp(tester);
  });

  testWidgets('the identity card is the shared header with the account actions', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: true),
        home: const Scaffold(body: DesktopProfileScreen()),
      ),
    );
    await settle(tester);

    expect(find.byType(ProfileHeader), findsOneWidget);
    expect(find.byType(ProfileBio), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProfileHeader),
        matching: find.byTooltip(LocalizationService().translate('logout')),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeApp(tester);
  });

  testWidgets('a second visit opens with the bio already in place', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(() => tester.view.reset());

    Widget screen() => MaterialApp(
      theme: AppTheme.build(inkPalette, showTooltips: false),
      home: Scaffold(body: DesktopProfileScreen(key: UniqueKey())),
    );
    await tester.pumpWidget(screen());
    await settle(tester);

    await tester.pumpWidget(screen());
    expect(find.byType(ProfileBio), findsOneWidget);
    await disposeApp(tester);
  });
}
