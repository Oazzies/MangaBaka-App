import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_feed_view.dart';

import '../../support/activity_fixtures.dart';
import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('retry after a failed refresh refreshes again', (tester) async {
    final cursors = <String?>[];
    var fail = false;
    final controller = ActivityFeedController(
      query: const ActivityQuery(),
      load: (_, cursor, _) async {
        cursors.add(cursor);
        if (fail) throw NetworkException(message: 'offline');
        return ActivityPage.fromJson(ActivityFixtures.page(cursor));
      },
    );
    addTearDown(controller.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(body: ActivityFeedView(controller: controller)),
      ),
    );
    await controller.refresh();
    await settle(tester);
    expect(cursors.first, isNull);

    fail = true;
    await controller.refresh();
    await settle(tester);
    await tester.dragUntilVisible(
      find.text('Retry'),
      find.byType(CustomScrollView),
      const Offset(0, -600),
    );
    cursors.clear();
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(cursors, isNotEmpty);
    expect(cursors.first, isNull);
  });

  testWidgets('a pull shows one indicator, a quiet refresh shows the line', (
    tester,
  ) async {
    var gate = Completer<void>()..complete();
    final controller = ActivityFeedController(
      query: const ActivityQuery(),
      load: (_, cursor, _) async {
        await gate.future;
        return ActivityPage.fromJson(ActivityFixtures.page(cursor));
      },
    );
    addTearDown(controller.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(body: ActivityFeedView(controller: controller)),
      ),
    );
    await controller.refresh();
    await settle(tester);
    expect(find.byType(MbRefreshIndicator), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsNothing);

    gate = Completer<void>();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.refreshing, isTrue);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    gate.complete();
    await settle(tester);

    gate = Completer<void>();
    final quiet = controller.refresh();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    gate.complete();
    await quiet;
    await settle(tester);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
