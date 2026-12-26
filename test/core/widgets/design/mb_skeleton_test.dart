import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';

void main() {
  int running() => SchedulerBinding.instance.transientCallbackCount;

  Widget page({bool ticking = true, bool still = false, int blocks = 3}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: TickerMode(
            enabled: ticking,
            child: Column(
              children: [
                for (var i = 0; i < blocks; i++)
                  MbSkeleton(key: ValueKey(i), width: 80, height: 20),
              ],
            ),
          ),
        ),
      );

  testWidgets('blocks move on one clock, without building or laying out', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pump(const Duration(seconds: 1));
    expect(running(), 1);

    final block = tester.renderObject(find.byKey(const ValueKey(0)));
    var builds = 0;
    debugOnRebuildDirtyWidget = (_, _) => builds++;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pump(const Duration(milliseconds: 100));
    debugOnRebuildDirtyWidget = null;
    expect(builds, 0);
    expect(block.debugNeedsLayout, isFalse);

    await tester.pumpWidget(page(blocks: 0));
    await tester.pump(const Duration(seconds: 1));
    expect(running(), 0, reason: 'nothing left to move');
  });

  testWidgets('they rest off screen and with reduced motion', (tester) async {
    await tester.pumpWidget(page());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(page(ticking: false));
    await tester.pump(const Duration(seconds: 1));
    expect(running(), 0);

    await tester.pumpWidget(page(still: true));
    await tester.pump(const Duration(seconds: 1));
    expect(running(), 0);

    await tester.pumpWidget(page());
    await tester.pump();
    expect(running(), 1);
    await tester.pumpWidget(const SizedBox());
  });
}
