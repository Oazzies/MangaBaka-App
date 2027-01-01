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

  group('the primary button on a keyboard', () {
    Future<void> pump(WidgetTester tester, List<Widget> children) =>
        tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(inkPalette, showTooltips: false),
            home: Scaffold(body: Column(children: children)),
          ),
        );

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    testWidgets('Tab goes from one to the next and skips a disabled one', (
      tester,
    ) async {
      await pump(tester, [
        MbPrimaryButton(label: 'first', onPressed: () {}),
        const MbPrimaryButton(label: 'off'),
        MbPrimaryButton(label: 'last', onPressed: () {}),
      ]);
      expect(_ringShown(tester, 'FIRST'), isFalse);

      await press(tester, LogicalKeyboardKey.tab);
      expect(_ringShown(tester, 'FIRST'), isTrue);

      await press(tester, LogicalKeyboardKey.tab);
      expect(_ringShown(tester, 'FIRST'), isFalse);
      expect(_ringShown(tester, 'OFF'), isFalse);
      expect(_ringShown(tester, 'LAST'), isTrue);
    });

    testWidgets('Enter and Space press it, also where the screen uses Space', (
      tester,
    ) async {
      var presses = 0;
      var taken = 0;
      await pump(tester, [
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.space): () => taken++,
          },
          child: MbPrimaryButton(label: 'go', onPressed: () => presses++),
        ),
      ]);

      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);
      expect(presses, 1);
      await press(tester, LogicalKeyboardKey.space);
      expect(presses, 2);
      expect(taken, 0);
    });

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('holding ${key.debugName} down is one press', (tester) async {
        var presses = 0;
        await pump(tester, [
          MbPrimaryButton(label: 'go', onPressed: () => presses++),
        ]);
        await press(tester, LogicalKeyboardKey.tab);

        await tester.sendKeyDownEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);

        expect(presses, 1);
      });
    }

    for (final live in [true, false]) {
      testWidgets('while busy it keeps its place and does nothing, '
          '${live ? 'with' : 'without'} an action', (tester) async {
        var presses = 0;
        Future<void> show({required bool busy}) => pump(tester, [
          MbPrimaryButton(
            label: 'save',
            busy: busy,
            onPressed: busy && !live ? null : () => presses++,
          ),
        ]);
        await show(busy: false);
        await press(tester, LogicalKeyboardKey.tab);

        await show(busy: true);
        await press(tester, LogicalKeyboardKey.enter);
        expect(presses, 0);

        await show(busy: false);
        expect(_ringShown(tester, 'SAVE'), isTrue);
        await press(tester, LogicalKeyboardKey.enter);
        expect(presses, 1);
      });
    }

    testWidgets('the ring has green on both sides', (tester) async {
      await pump(tester, [MbPrimaryButton(label: 'go', onPressed: () {})]);
      await press(tester, LogicalKeyboardKey.tab);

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

    testWidgets('the ring goes away once you touch the screen', (tester) async {
      await pump(tester, [
        MbPrimaryButton(label: 'go', onPressed: () {}),
        const SizedBox(height: 40, child: Text('elsewhere')),
      ]);
      await press(tester, LogicalKeyboardKey.tab);
      expect(_ringShown(tester, 'GO'), isTrue);

      await tester.tap(find.text('elsewhere'));
      await tester.pump();

      expect(_ringShown(tester, 'GO'), isFalse);
    });

    testWidgets('a screen reader still finds one thing to press', (
      tester,
    ) async {
      await pump(tester, [MbPrimaryButton(label: 'go', onPressed: () {})]);

      expect(
        tester.getSemantics(find.text('GO')),
        isSemantics(label: 'GO', hasTapAction: true, isFocusable: true),
      );
    });
  });
}
