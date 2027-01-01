import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_list.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_tile.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_text.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/activity_fixtures.dart';
import '../../support/test_app.dart';

ActivitySeriesCard _series(Map<String, dynamic> json) =>
    ActivityCard.tryParse(json)! as ActivitySeriesCard;

ActivitySeriesCard _reset({Map<String, dynamic>? state}) => _series(
  ActivityFixtures.seriesCard(
    1,
    state: state,
    rating: null,
    progress: const {
      'chapter': {'from': 94, 'to': null},
      'volume': {'from': null, 'to': null},
    },
  ),
);

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  group('ActivityText.changes', () {
    final l10n = LocalizationService();

    test('reads the guide example as its pieces', () {
      expect(
        ActivityText.changes(_series(ActivityFixtures.seriesCard(1)), l10n),
        ['Reading → Completed', 'Ch. 94 → 189', 'Rated 80 (was 75)'],
      );
    });

    test('added, removed, a correction and a cleared rating', () {
      final added = _series(
        ActivityFixtures.seriesCard(
          1,
          state: const {'from': null, 'to': 'considering'},
          rating: const {'from': null, 'to': 72.5},
          progress: const {
            'chapter': {'from': null, 'to': 12},
            'volume': {'from': 10, 'to': 6},
          },
        ),
      );
      expect(ActivityText.changes(added, l10n), [
        'Added as Considering',
        'Ch. 12',
        'Vol. 10 → 6',
        'Rated 72.5',
      ]);
      final removed = _series(
        ActivityFixtures.seriesCard(
          1,
          state: const {'from': 'reading', 'to': null},
          rating: const {'from': 60, 'to': null},
          progress: null,
        ),
      );
      expect(ActivityText.changes(removed, l10n), [
        'Removed from library',
        'Rating cleared',
      ]);
    });

    test('progress set back to nothing ends at 0, unless the series left', () {
      expect(ActivityText.changes(_reset(), l10n), ['Ch. 94 → 0']);
      expect(
        ActivityText.changes(
          _reset(state: const {'from': 'reading', 'to': null}),
          l10n,
        ),
        ['Removed from library'],
      );
    });

    test('bulk and update counts', () {
      final bulk = ActivityCard.tryParse(ActivityFixtures.bulkCard())!;
      expect(
        ActivityText.bulk(bulk as ActivityBulkCard, l10n),
        'Added 412 series',
      );
      expect(ActivityText.updates(1, l10n), '1 update');
      expect(ActivityText.updates(11, l10n), '11 updates');
    });
  });

  testWidgets('ActivityText.range is as short as the session allows', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    final now = DateTime(2026, 12, 8, 12);
    String range(DateTime? a, DateTime? b) =>
        ActivityText.range(context, a, b, now: now);

    expect(range(null, null), '');
    final at = DateTime(2026, 11, 17, 12, 19);
    expect(range(at, at), 'Nov 17, 12:19 PM');
    expect(range(null, at), 'Nov 17, 12:19 PM');
    expect(
      range(at, DateTime(2026, 11, 17, 17, 27)),
      'Nov 17, 12:19 PM – 5:27 PM',
    );
    expect(range(at, DateTime(2026, 11, 19, 1)), 'Nov 17 – Nov 19');
    expect(
      range(DateTime(2025, 12, 30), DateTime(2026, 1, 2)),
      'Dec 30, 2025 – Jan 2',
    );
    expect(
      ActivityText.when(context, DateTime(2026, 12, 8, 9, 5), now: now),
      '9:05 AM',
    );
    expect(ActivityText.when(context, at, now: now), 'Nov 17');
  });

  testWidgets('activity dates use the app date format and 24-hour setting', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(alwaysUse24HourFormat: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(),
        ),
      ),
    );
    final context = tester.element(find.byType(SizedBox));
    final now = DateTime(2026, 12, 8, 12);
    final at = DateTime(2026, 11, 17, 12, 19);
    expect(
      ActivityText.range(context, at, DateTime(2026, 11, 17, 17, 27), now: now),
      'Nov 17, 12:19 – 17:27',
    );
    expect(
      ActivityText.when(context, DateTime(2026, 12, 8, 9, 5), now: now),
      '09:05',
    );
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool dark = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(
          dark ? inkPalette : ThemePresets.fallback.light!,
          showTooltips: false,
        ),
        home: Scaffold(body: child),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  for (final dark in [true, false]) {
    testWidgets('list tiles render both kinds (dark: $dark)', (tester) async {
      final cards = ActivityCard.listFrom([
        ActivityFixtures.bulkCard(action: 'removed', count: 51),
        ActivityFixtures.seriesCard(9001)..['is_private'] = true,
      ]);
      await pump(
        tester,
        CustomScrollView(slivers: [SliverActivityCards(cards: cards)]),
        dark: dark,
      );
      expect(find.text('Removed 51 series'), findsOneWidget);
      expect(find.text('Vagabond'), findsOneWidget);
      expect(
        find.text('Reading → Completed · Ch. 94 → 189 · Rated 80 (was 75)'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the list and the rail show progress set back to nothing', (
    tester,
  ) async {
    await pump(tester, ActivityCardList(cards: [_reset()]));
    expect(find.text('Ch. 94 → 0'), findsOneWidget);
    await pump(tester, ActivityRail(title: 'Recent', cards: [_reset()]));
    expect(find.text('Ch. 94 → 0'), findsOneWidget);
  });

  testWidgets('tapping a series card opens the series', (tester) async {
    final cards = ActivityCard.listFrom([ActivityFixtures.seriesCard(9001)]);
    await pump(tester, ActivityCardList(cards: cards));
    await tester.tap(find.byType(ActivityCardTile));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the rail keeps its height empty, loading and filled', (
    tester,
  ) async {
    Future<double> heightOf(ActivityRail rail) async {
      await pump(tester, Align(alignment: Alignment.topCenter, child: rail));
      return tester.getSize(find.byType(ActivityRail)).height;
    }

    final empty = await heightOf(
      const ActivityRail(title: 'Recent', cards: []),
    );
    expect(find.text('No reading activity yet'), findsOneWidget);
    final loading = await heightOf(
      const ActivityRail(title: 'Recent', cards: [], loading: true),
    );
    final filled = await heightOf(
      ActivityRail(
        title: 'Recent',
        cards: ActivityCard.listFrom([
          ActivityFixtures.seriesCard(9001),
          ActivityFixtures.bulkCard(),
        ]),
      ),
    );
    expect(find.byType(ActivityRailTile), findsNWidgets(2));
    expect(loading, empty);
    expect(filled, empty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rail tiles clip at the rail edge like the other rails', (
    tester,
  ) async {
    await pump(
      tester,
      ActivityRail(
        title: 'Recent',
        gutter: 0,
        cards: ActivityCard.listFrom([
          for (var i = 0; i < 6; i++) ActivityFixtures.seriesCard(9001 + i),
        ]),
      ),
    );
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.clipBehavior, Clip.hardEdge);
  });

  testWidgets('a failed rail offers a retry', (tester) async {
    var retried = false;
    await pump(
      tester,
      ActivityRail(
        title: 'Recent',
        cards: const [],
        error: Exception('x'),
        onRetry: () => retried = true,
      ),
    );
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });
}
