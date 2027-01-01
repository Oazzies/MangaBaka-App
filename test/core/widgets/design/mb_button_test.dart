import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

bool _ringShown(WidgetTester tester, String label) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.ancestor(
          of: find.text(label),
          matching: find.byType(FocusRing),
        ),
        matching: find.byType(CustomPaint),
      ),
    )
    .any((paint) => paint.foregroundPainter != null);

Future<void> _pump(WidgetTester tester, List<Widget> children) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(body: Column(children: children)),
      ),
    );

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

typedef _Build =
    Widget Function(String label, VoidCallback? onPressed, {bool busy});

void main() {
  Future<Text> pumpLabel(WidgetTester tester, VoidCallback? onPressed) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Center(
          child: SizedBox(
            width: 160,
            child: MbSecondaryButton(
              label: 'a label far too long for the button',
              icon: Icons.copy_rounded,
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    );
    return tester.widget<Text>(find.byType(Text));
  }

  testWidgets('a disabled secondary button fades its label and icon', (
    tester,
  ) async {
    final enabled = await pumpLabel(tester, () {});
    final disabled = await pumpLabel(tester, null);
    final icon = tester.widget<Icon>(find.byType(Icon));

    expect(enabled.style!.color, inkPalette.text);
    expect(disabled.style!.color, inkPalette.text.withValues(alpha: 0.38));
    expect(icon.color, disabled.style!.color);
  });

  testWidgets('a long secondary label stays on one line', (tester) async {
    final label = await pumpLabel(tester, () {});

    expect(label.maxLines, 1);
    expect(tester.getSize(find.byType(MbSecondaryButton)).height, lessThan(60));
  });

  for (final (name, build) in <(String, _Build)>[
    (
      'primary',
      (label, onPressed, {busy = false}) =>
          MbPrimaryButton(label: label, onPressed: onPressed, busy: busy),
    ),
    (
      'secondary',
      (label, onPressed, {busy = false}) =>
          MbSecondaryButton(label: label, onPressed: onPressed, busy: busy),
    ),
  ]) {
    group('the $name button on a keyboard', () {
      testWidgets('Tab goes from one to the next and skips a disabled one', (
        tester,
      ) async {
        await _pump(tester, [
          build('first', () {}),
          build('off', null),
          build('last', () {}),
        ]);
        expect(_ringShown(tester, 'FIRST'), isFalse);

        await _press(tester, LogicalKeyboardKey.tab);
        expect(_ringShown(tester, 'FIRST'), isTrue);

        await _press(tester, LogicalKeyboardKey.tab);
        expect(_ringShown(tester, 'FIRST'), isFalse);
        expect(_ringShown(tester, 'OFF'), isFalse);
        expect(_ringShown(tester, 'LAST'), isTrue);
      });

      testWidgets(
        'Enter and Space press it, also where the screen uses Space',
        (tester) async {
          var presses = 0;
          var taken = 0;
          await _pump(tester, [
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.space): () => taken++,
              },
              child: build('go', () => presses++),
            ),
          ]);

          await _press(tester, LogicalKeyboardKey.tab);
          await _press(tester, LogicalKeyboardKey.enter);
          expect(presses, 1);
          await _press(tester, LogicalKeyboardKey.space);
          expect(presses, 2);
          expect(taken, 0);
        },
      );

      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.space,
      ]) {
        testWidgets('holding ${key.debugName} down is one press', (
          tester,
        ) async {
          var presses = 0;
          await _pump(tester, [build('go', () => presses++)]);
          await _press(tester, LogicalKeyboardKey.tab);

          await tester.sendKeyDownEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await tester.sendKeyUpEvent(key);

          expect(presses, 1);
        });
      }

      testWidgets('the ring goes away once you touch the screen', (
        tester,
      ) async {
        await _pump(tester, [
          build('go', () {}),
          const SizedBox(height: 40, child: Text('elsewhere')),
        ]);
        await _press(tester, LogicalKeyboardKey.tab);
        expect(_ringShown(tester, 'GO'), isTrue);

        await tester.tap(find.text('elsewhere'));
        await tester.pump();

        expect(_ringShown(tester, 'GO'), isFalse);
      });

      testWidgets('a screen reader still finds one thing to press', (
        tester,
      ) async {
        await _pump(tester, [build('go', () {})]);

        expect(
          tester.getSemantics(find.text('GO')),
          isSemantics(label: 'GO', hasTapAction: true, isFocusable: true),
        );
      });

      for (final live in [true, false]) {
        testWidgets('while busy it keeps its place and does '
            'nothing, ${live ? 'with' : 'without'} an action', (tester) async {
          var presses = 0;
          Future<void> show({required bool busy}) => _pump(tester, [
            build('save', busy && !live ? null : () => presses++, busy: busy),
          ]);
          await show(busy: false);
          await _press(tester, LogicalKeyboardKey.tab);

          await show(busy: true);
          await _press(tester, LogicalKeyboardKey.enter);
          expect(presses, 0);

          await show(busy: false);
          expect(_ringShown(tester, 'SAVE'), isTrue);
          await _press(tester, LogicalKeyboardKey.enter);
          expect(presses, 1);
        });
      }
    });
  }

  testWidgets('the ring on the primary button has green on both sides', (
    tester,
  ) async {
    await _pump(tester, [MbPrimaryButton(label: 'go', onPressed: () {})]);
    await _press(tester, LogicalKeyboardKey.tab);

    final button = Offset.zero & tester.getSize(find.byType(MbPrimaryButton));
    expect(
      find.descendant(
        of: find.byType(FocusRing),
        matching: find.byType(CustomPaint),
      ),
      paints..something((method, arguments) {
        if (method != #drawRRect) return false;
        final paint = arguments[1] as Paint;
        return paint.style == PaintingStyle.stroke &&
            (arguments[0] as RRect).outerRect == button.deflate(4);
      }),
    );
  });
}
