import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';

void main() {
  Widget host(Widget? child, {double width = 300}) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: MbReveal(child: child),
      ),
    ),
  );
  const child = SizedBox(key: ValueKey('child'), height: 80);
  double height(WidgetTester tester) =>
      tester.getSize(find.byType(MbReveal)).height;

  testWidgets('folds open and shut', (tester) async {
    await tester.pumpWidget(host(null));
    expect(height(tester), 0);

    await tester.pumpWidget(host(child));
    await tester.pump(const Duration(milliseconds: 60));
    expect(height(tester), inExclusiveRange(0, 80));
    await tester.pumpAndSettle();
    expect(height(tester), 80);

    await tester.pumpWidget(host(null));
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byKey(const ValueKey('child')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(height(tester), 0);
    expect(find.byKey(const ValueKey('child')), findsNothing);
  });

  testWidgets('follows a new width at once', (tester) async {
    Widget ratio(double width) => host(
      const AspectRatio(
        aspectRatio: 2,
        child: ColoredBox(color: Color(0x00000000)),
      ),
      width: width,
    );
    await tester.pumpWidget(ratio(300));
    expect(height(tester), 150);
    await tester.pumpWidget(ratio(200));
    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
