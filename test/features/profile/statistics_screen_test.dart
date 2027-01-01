import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/profile/screens/statistics_screen.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_bar_chart.dart';

import '../../support/statistics_fixtures.dart';
import '../../support/test_app.dart';

void main() {
  final now = DateTime.now();
  late FakeReadingHistory history;
  late FakeStatistics statistics;

  Future<void> environment({bool signedIn = true}) async {
    await setUpEnvironment(Environment(signedIn: signedIn));
    await getIt.unregister<StatisticsService>();
    await getIt.unregister<ReadingHistoryService>();
    history = FakeReadingHistory(
      StatisticsFixtures.monthly(now, [40, 0, 120, 75]),
    );
    statistics = FakeStatistics(StatisticsFixtures.full);
    getIt
      ..registerSingleton<StatisticsService>(statistics)
      ..registerSingleton<ReadingHistoryService>(history);
  }

  setUpAll(loadAppFonts);
  setUp(environment);
  tearDown(tearDownEnvironment);

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(412, 2600),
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
        home: const StatisticsScreen(),
      ),
    );
    await settle(tester);
  }

  Finder inMonths(Finder finder) =>
      find.descendant(of: find.byType(ReadingPerMonthChart), matching: finder);

  String month(int back) => AppDateUtils.formatMonth(
    DateTime(now.year, now.month - back),
  ).toUpperCase();

  testWidgets('the sections come in order', (tester) async {
    await pump(tester);
    final tops = [
      for (final title in [
        'READING OVERVIEW',
        'READING PER MONTH',
        'SCORE SPREAD',
        'GENRES',
        'STANDOUT PICKS',
        'YOUR PUBLISHERS',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('Slice Of Life'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('this month shows first, and a tap picks another', (
    tester,
  ) async {
    await pump(tester);
    expect(inMonths(find.text('75')), findsOneWidget);
    expect(inMonths(find.text(month(0))), findsOneWidget);

    await tester.tap(
      inMonths(
        find.text(
          AppDateUtils.formatShortMonth(DateTime(now.year, now.month - 1)),
        ),
      ),
    );
    await tester.pump();
    expect(inMonths(find.text('120')), findsOneWidget);
    expect(inMonths(find.text(month(1))), findsOneWidget);

    await tester.tap(inMonths(find.text('VOLUMES')));
    await tester.pumpAndSettle();
    expect(inMonths(find.text('12')), findsOneWidget);
    expect(inMonths(find.text(month(1))), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('pointing at a month shows it until the pointer leaves', (
    tester,
  ) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getCenter(
        inMonths(
          find.text(
            AppDateUtils.formatShortMonth(DateTime(now.year, now.month - 1)),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(inMonths(find.text(month(1))), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(inMonths(find.text(month(0))), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('only asks for the last twelve months', (tester) async {
    await pump(tester);
    expect(history.asked, [DateTime(now.year, now.month - 11)]);
    await disposeApp(tester);
  });

  testWidgets('the most common score shows first', (tester) async {
    await pump(tester);
    expect(find.text('RATED 71–80'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('loading, empty and failed keep the height of the chart', (
    tester,
  ) async {
    await pump(tester);
    final height = tester.getSize(find.byType(ReadingPerMonthChart)).height;
    await disposeApp(tester);

    final wait = Completer<void>();
    history.hold = wait.future;
    await pump(tester);
    expect(inMonths(find.byType(MbSkeleton)), findsOneWidget);
    expect(tester.getSize(find.byType(ReadingPerMonthChart)).height, height);

    history.failure = NetworkException(message: 'offline');
    wait.complete();
    await settle(tester);
    expect(inMonths(find.text('Retry')), findsOneWidget);
    expect(tester.getSize(find.byType(ReadingPerMonthChart)).height, height);

    history
      ..hold = null
      ..failure = null
      ..cards = [];
    await tester.tap(inMonths(find.text('Retry')));
    await settle(tester);
    expect(inMonths(find.text('No reading activity yet')), findsOneWidget);
    expect(tester.getSize(find.byType(ReadingPerMonthChart)).height, height);
    await disposeApp(tester);
  });

  testWidgets('someone who only tracks volumes starts on volumes', (
    tester,
  ) async {
    history.cards = [StatisticsFixtures.card(1, now, volumes: 7)];
    await pump(tester);
    expect(inMonths(find.text('7')), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('without scores or genres those sections stay away', (
    tester,
  ) async {
    statistics.result = StatisticsService.empty;
    await pump(tester);
    expect(find.text('SCORE SPREAD'), findsNothing);
    expect(find.text('GENRES'), findsNothing);
    expect(find.text('STANDOUT PICKS'), findsNothing);
    expect(find.text('READING PER MONTH'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a full year fits a narrow phone with large text', (
    tester,
  ) async {
    history.cards = StatisticsFixtures.monthly(now, List.filled(12, 1234));
    await pump(tester, size: const Size(320, 3200), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widgetList<StatisticBarChart>(find.byType(StatisticBarChart))
          .first
          .bars,
      hasLength(12),
    );
    final baselines = {
      for (final bar in tester.renderObjectList<RenderBox>(
        inMonths(find.byType(AnimatedFractionallySizedBox)),
      ))
        bar.localToGlobal(Offset(0, bar.size.height)).dy,
    };
    expect(baselines, hasLength(1));
    await disposeApp(tester);
  });

  testWidgets('an error fits a narrow phone with large text', (tester) async {
    history.failure = NetworkException(message: 'offline');
    await pump(tester, size: const Size(320, 3200), textScale: 2);
    expect(inMonths(find.text('Retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeApp(tester);
  });

  testWidgets('signed out there is no reading per month', (tester) async {
    await tester.runAsync(() => environment(signedIn: false));
    await pump(tester);
    expect(find.text('READING PER MONTH'), findsNothing);
    expect(history.asked, isEmpty);
    await disposeApp(tester);
  });
}
