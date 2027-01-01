import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/screens/series_history_screen.dart';
import 'package:mangabaka_app/features/activity/widgets/series_history_list.dart';
import 'package:mangabaka_app/features/activity/widgets/series_history_row.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/activity_fixtures.dart';
import '../../support/fake_backend.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _Backend extends FakeBackend {
  (int, Object?)? feed;
  (int, Object?)? entry;

  @override
  (int, Object?) respond(Uri uri) {
    final answer = super.respond(uri);
    if (uri.path == '/v2/my/activity') return feed ?? answer;
    if (uri.path.startsWith('/v1/my/library/')) return entry ?? answer;
    return answer;
  }
}

void main() {
  late _Backend backend;

  setUp(() async {
    await setUpEnvironment(const Environment());
    HttpOverrides.global = backend = _Backend();
  });
  tearDown(tearDownEnvironment);

  const noSteps = (
    200,
    {
      'status': 200,
      'pagination': {'limit': 30, 'cursor': null, 'more': false},
      'data': <Object>[],
    },
  );

  Future<void> pump(
    WidgetTester tester, {
    Widget home = const SeriesHistoryScreen(
      seriesId: '920',
      seriesTitle: 'Vagabond',
    ),
    Size size = const Size(390, 844),
  }) async {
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

  testWidgets('shows both dates and every session down to the add', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('HISTORY'), findsOneWidget);
    expect(find.text('Mar 3, 2024'), findsOneWidget);
    expect(find.text('Nov 17, 2026'), findsOneWidget);
    expect(
      find.text(
        'Reading → Completed\u00A0· Ch. 94 → 189\u00A0· Vol. 11 → 21\u00A0· '
        'Rated 80 (was 75)',
      ),
      findsOneWidget,
    );
    expect(find.text('Added as Plan to Read'), findsOneWidget);
    expect(find.text('Vagabond'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a session that changed nothing in the end says so', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('2 updates'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('one known date stands alone', (tester) async {
    backend.entry = (200, ActivityFixtures.entry(finished: null));
    await pump(tester);
    expect(find.text('STARTED'), findsOneWidget);
    expect(find.text('FINISHED'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('without steps the page says so and keeps the dates', (
    tester,
  ) async {
    backend.feed = noSteps;
    await pump(tester);
    expect(find.text('No history yet'), findsOneWidget);
    expect(find.text('Mar 3, 2024'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a failed load can be retried', (tester) async {
    backend.feed = (500, {'status': 500});
    await pump(tester);
    expect(find.byType(SeriesHistoryTile), findsNothing);
    backend.feed = null;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.byType(SeriesHistoryTile), findsWidgets);
    expect(find.text('Mar 3, 2024'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a new session on top leaves the others in place', (
    tester,
  ) async {
    final all = ActivityPage.fromJson(ActivityFixtures.history(null)).cards;
    Widget list(List<ActivityCard> cards) => Scaffold(
      body: CustomScrollView(slivers: [SliverSeriesHistory(cards: cards)]),
    );
    State row() => tester.state(
      find.byWidgetPredicate(
        (w) => w is MbEntrance && w.key == ValueKey(all[1].id),
      ),
    );
    await pump(tester, home: list(all.sublist(1)));
    final before = row();
    await pump(tester, home: list(all));
    expect(row(), same(before));
    await disposeApp(tester);
  });

  testWidgets('on desktop the header names the series', (tester) async {
    DesktopLayout.debugOverride = true;
    await pump(tester, size: const Size(1280, 800));
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.text('Vagabond'), findsOneWidget);
    expect(
      tester.getSize(find.byType(SeriesHistoryTile).first).width,
      lessThanOrEqualTo(800),
    );
    await disposeApp(tester);
  });

  for (final (layout, size) in [
    ('phone', const Size(390, 844)),
    ('wide', const Size(1280, 800)),
  ]) {
    testWidgets('the library card opens it on a $layout page', (tester) async {
      await pump(
        tester,
        home: SeriesDetailScreen(series: Fixtures.series(2)),
        size: size,
      );
      final row = find.byType(SeriesHistoryRow);
      await tester.ensureVisible(row);
      await settle(tester);
      await tester.tap(row);
      await settle(tester);
      expect(find.byType(SeriesHistoryScreen), findsOneWidget);
      expect(
        backend.requests
            .where((u) => u.path == '/v2/my/activity')
            .map((u) => u.queryParametersAll['series_id']),
        allOf(isNotEmpty, everyElement([Fixtures.series(2).id])),
      );
      await disposeApp(tester);
    });
  }
}
