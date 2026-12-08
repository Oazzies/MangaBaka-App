import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';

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
}
