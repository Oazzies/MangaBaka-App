import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

final _options = [for (var i = 0; i < 40; i++) (i, 'Option $i')];

Future<void> _openSheet(
  WidgetTester tester, {
  required Size size,
  String? subtitle,
  required ValueChanged<int> onSelected,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(inkPalette, showTooltips: false),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMbOptionSheet<int>(
              context,
              title: 'Pick one',
              subtitle: subtitle,
              options: _options,
              current: 0,
              onSelected: onSelected,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => DesktopLayout.debugOverride = null);

  testWidgets('the sheet shows its subtitle under the title', (tester) async {
    await _openSheet(
      tester,
      size: const Size(430, 900),
      subtitle: 'What the choice changes',
      onSelected: (_) {},
    );

    expect(find.text('PICK ONE'), findsOneWidget);
    expect(find.text('What the choice changes'), findsOneWidget);
  });

  for (final (name, size, desktop) in [
    ('phone sheet', const Size(430, 900), false),
    ('desktop dialog', const Size(1100, 700), true),
  ]) {
    testWidgets('a long list in the $name scrolls to a lower option', (
      tester,
    ) async {
      DesktopLayout.debugOverride = desktop;
      int? picked;
      await _openSheet(tester, size: size, onSelected: (v) => picked = v);

      expect(find.byType(desktop ? Dialog : BottomSheet), findsOneWidget);
      expect(find.text('Option 39'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Option 39'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('Option 39'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Option 39'));
      await tester.pumpAndSettle();

      expect(picked, 39);
      expect(find.text('PICK ONE'), findsNothing);
    });
  }
}
