import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/profile_block_data.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_heatmap_block.dart';

import '../../support/profile_header_harness.dart';

void main() {
  setUp(setUpProfileHeader);

  CustomPainter painter(WidgetTester tester) => tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(ActivityHeatmap),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter!;

  testWidgets('the heatmap repaints only when its days change', (tester) async {
    final today = DateTime(2026, 12, 8);
    final days = [HeatmapDay(DateTime(2026, 12, 7), 3)];
    Future<void> show(List<HeatmapDay> d) =>
        pumpProfileHeader(tester, ActivityHeatmap(days: d, today: today));

    await show(days);
    final first = painter(tester);
    await show(days);
    expect(painter(tester).shouldRepaint(first), isFalse);

    final second = painter(tester);
    await show([HeatmapDay(DateTime(2026, 12, 7), 4)]);
    expect(painter(tester).shouldRepaint(second), isTrue);
  });
}
