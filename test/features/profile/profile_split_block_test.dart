import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';

import '../../support/profile_block_fixtures.dart';
import '../../support/test_app.dart';

typedef F = ProfileBlockFixtures;

void main() {
  setUp(() async => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('a column keeps its sideways scroll when the split turns', (
    tester,
  ) async {
    final blocks = ProfileBlock.listFrom([
      F.split([
        F.libraryRow(id: 'left', count: 12),
        F.libraryRow(id: 'right', count: 12),
      ]),
    ]);
    Future<void> show(double width) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 1200);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: Scaffold(
            body: ListView(children: [ProfileBlocksView(blocks: blocks)]),
          ),
        ),
      );
      await settle(tester);
    }

    addTearDown(tester.view.reset);
    ScrollPosition leftRow() => tester
        .state<ScrollableState>(
          find
              .byWidgetPredicate(
                (w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.right,
              )
              .first,
        )
        .position;

    await show(390);
    leftRow().jumpTo(200);
    await tester.pump();
    await show(900);
    expect(leftRow().pixels, 200);
    await show(390);
    expect(leftRow().pixels, 200);
    await disposeApp(tester);
  });
}
