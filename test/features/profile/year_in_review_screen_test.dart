import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/screens/statistics_screen.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';

import '../../support/statistics_fixtures.dart';
import '../../support/test_app.dart';
import '../../support/year_in_review_fixtures.dart';

void main() {
  late FakeYearInReview reviews;

  Future<void> environment({bool signedIn = true}) async {
    await setUpEnvironment(Environment(signedIn: signedIn));
    await getIt.unregister<YearInReviewService>();
    getIt.registerSingleton<YearInReviewService>(reviews);
  }

  setUpAll(loadAppFonts);
  setUp(() {
    reviews = FakeYearInReview();
    return environment();
  });
  tearDown(tearDownEnvironment);

  Future<void> pump(
    WidgetTester tester, {
    Widget screen = const YearInReviewScreen(year: 2026),
    Size size = const Size(412, 2200),
    double textScale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    );
    await settle(tester);
  }

  IconButton share(WidgetTester tester) => tester.widget<IconButton>(
    find.widgetWithIcon(IconButton, Icons.share_rounded),
  );

  testWidgets('a full year, opened on its busiest month', (tester) async {
    await pump(tester);
    expect(find.text('2026 IN REVIEW'), findsOneWidget);
    expect(find.text('1052'), findsOneWidget);
    expect(find.text('MAY 2026'), findsOneWidget);
    expect(find.text('205'), findsOneWidget);
    final tops = [
      for (final title in [
        'SERIES FINISHED',
        'READING PER MONTH',
        'TOP GENRES',
        'HIGHEST RATED',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('Vagabond'), findsOneWidget);
    expect(find.text('Blue Period'), findsNothing);
    expect(share(tester).onPressed, isNotNull);
    await disposeApp(tester);
  });

  testWidgets('parts without anything stay away', (tester) async {
    reviews.review = (year) => buildYearInReview(
      year,
      owner: 'u1',
      cards: [StatisticsFixtures.card(1, DateTime(year, 11, 3), chapters: 12)],
      library: const {},
      hiddenRatings: const {},
    );
    await pump(tester);
    expect(find.text('CHAPTERS READ'), findsOneWidget);
    expect(find.text('NOVEMBER 2026'), findsOneWidget);
    for (final gone in [
      'SERIES FINISHED',
      'VOLUMES READ',
      'VOLUMES',
      'TOP GENRES',
      'HIGHEST RATED',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    await disposeApp(tester);
  });

  testWidgets('a year without reading says so and can not be shared', (
    tester,
  ) async {
    reviews.review = (year) => YearInReviewFixtures.empty(year: year);
    await pump(tester);
    expect(find.text('No reading activity yet'), findsOneWidget);
    expect(share(tester).onPressed, isNull);
    await disposeApp(tester);
  });

  testWidgets('a failed load can be retried', (tester) async {
    reviews.failure = NetworkException(message: 'offline');
    await pump(tester);
    expect(share(tester).onPressed, isNull);
    reviews.failure = null;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.text('1052'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('reads again once the library has come in', (tester) async {
    final sync = getIt<LibraryService>().syncStatus;
    sync.value = LibrarySyncStatus(isSyncing: true);
    await pump(tester);
    expect(find.text('1052'), findsOneWidget);
    expect(share(tester).onPressed, isNull);

    sync.value = const LibrarySyncStatus();
    await settle(tester);
    expect(reviews.loaded, [2026, 2026]);
    expect(share(tester).onPressed, isNotNull);
    await disposeApp(tester);
  });

  testWidgets('earlier years are one tap away once there are any', (
    tester,
  ) async {
    reviews.years = const [2027, 2026];
    await pump(tester, screen: const YearInReviewScreen(year: 2027));
    await tester.tap(find.text('2026'));
    await settle(tester);
    expect(find.text('2026 IN REVIEW'), findsOneWidget);
    expect(find.text('MAY 2026'), findsOneWidget);
    expect(reviews.loaded, [2027, 2026]);
    await disposeApp(tester);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await pump(tester, size: const Size(320, 3600), textScale: 2);
    expect(tester.takeException(), isNull);
    await disposeApp(tester);
  });

  group('the way in', () {
    final tile = find.byType(YearInReviewTile);

    testWidgets('the profile features it, and opens it', (tester) async {
      reviews.featuredYear = 2026;
      await pump(tester, screen: const ProfileScreen());
      await tester.pumpAndSettle();
      expect(tester.widget<YearInReviewTile>(tile).featured, isTrue);
      await tester.tap(tile);
      await settle(tester);
      expect(find.byType(YearInReviewScreen), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('not on the profile when there is none to feature', (
      tester,
    ) async {
      await pump(tester, screen: const ProfileScreen());
      expect(tile, findsNothing);
      await disposeApp(tester);
    });

    testWidgets('statistics always links to the newest year', (tester) async {
      reviews.years = const [2027, 2026];
      await pump(tester, screen: const StatisticsScreen());
      await tester.tap(tile);
      await settle(tester);
      expect(reviews.loaded, [2027]);
      await disposeApp(tester);
    });

    testWidgets('but not signed out, or before the first year is over', (
      tester,
    ) async {
      reviews.years = const [];
      await pump(tester, screen: const StatisticsScreen());
      expect(tile, findsNothing);
      await disposeApp(tester);

      reviews.years = const [2026];
      await tester.runAsync(() => environment(signedIn: false));
      await pump(tester, screen: const StatisticsScreen());
      expect(tile, findsNothing);
      await disposeApp(tester);
    });
  });
}
