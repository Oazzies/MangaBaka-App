import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_statistics.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_month_bars.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';

import '../support/statistics_fixtures.dart';
import '../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('the month chart keeps its place while the scores load', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1400, 700);
    addTearDown(tester.view.reset);
    final history = ReadingHistoryController(
      FakeReadingHistory(
        StatisticsFixtures.monthly(DateTime.now(), [40, 120, 75]),
      ),
    );
    addTearDown(history.dispose);
    await tester.runAsync(history.load);

    Future<(Rect, State)> withScores(List<int> scores) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: Scaffold(
            body: SingleChildScrollView(
              child: DesktopProfileCharts(history: history, scores: scores),
            ),
          ),
        ),
      );
      final chart = find.byType(ReadingPerMonthChart);
      final bars = find.descendant(
        of: chart,
        matching: find.byType(ReadingMonthBars),
      );
      return (tester.getRect(chart), tester.state(bars));
    }

    final waiting = await withScores(const []);
    final height = tester.getSize(find.byType(DesktopProfileCharts)).height;
    expect(await withScores(StatisticsFixtures.full.scoreSpread), waiting);
    expect(tester.getSize(find.byType(DesktopProfileCharts)).height, height);
  });
}
