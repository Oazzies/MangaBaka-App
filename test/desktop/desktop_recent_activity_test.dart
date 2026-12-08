import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_recent_activity.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';

import '../support/activity_fixtures.dart';
import '../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('the row keeps its height loading, empty, filled and failed', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);

    Future<double> heightWith(Future<ActivityPage> Function() load) async {
      final controller = ActivityFeedController(
        query: const ActivityQuery(),
        load: (_, _, _) => load(),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: Scaffold(
            body: ListView(
              children: [DesktopRecentActivity(controller: controller)],
            ),
          ),
        ),
      );
      controller.refresh().ignore();
      await tester.pump();
      await settle(tester);
      expect(find.byType(DesktopCarousel), findsOneWidget);
      return tester.getSize(find.byType(DesktopRecentActivity)).height;
    }

    final loading = await heightWith(() => Completer<ActivityPage>().future);
    final empty = await heightWith(
      () async => ActivityPage(cards: const [], cursor: null, hasMore: false),
    );
    expect(find.text('No reading activity yet'), findsOneWidget);
    final filled = await heightWith(
      () async => ActivityPage.fromJson(ActivityFixtures.page(null)),
    );
    expect(find.byType(ActivityRailTile), findsWidgets);
    final failed = await heightWith(
      () async => throw NetworkException(message: 'offline'),
    );
    expect(find.text('Retry'), findsOneWidget);

    expect(empty, filled);
    expect(failed, filled);
    expect(loading, filled);
    expect(tester.takeException(), isNull);
  });
}
