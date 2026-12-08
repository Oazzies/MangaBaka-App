import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/fit_or_else.dart';

Widget _at(double width) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: Align(
          alignment: Alignment.topLeft,
          child: FitOrElse(
            fallback: TextButton(onPressed: () {}, child: const Text('small')),
            child: SizedBox(
              width: 300,
              child: TextButton(onPressed: () {}, child: const Text('wide')),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<String?> _tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return null;
  return find
      .descendant(
        of: find.byWidget(focused.widget),
        matching: find.byType(Text),
      )
      .evaluate()
      .map((e) => (e.widget as Text).data)
      .firstOrNull;
}

void main() {
  testWidgets('Tab reaches only the branch that is shown', (tester) async {
    await tester.pumpWidget(_at(400));
    await tester.pumpAndSettle();
    expect(await _tab(tester), 'wide');
    expect(await _tab(tester), 'wide');

    await tester.pumpWidget(_at(200));
    await tester.pumpAndSettle();
    expect(await _tab(tester), 'small');
    expect(await _tab(tester), 'small');

    await tester.pumpWidget(_at(400));
    await tester.pumpAndSettle();
    expect(await _tab(tester), 'wide');
    expect(await _tab(tester), 'wide');
  });
}
