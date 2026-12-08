import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _ringShown(WidgetTester tester, Finder control) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.descendant(of: control, matching: find.byType(FocusRing)),
        matching: find.byType(CustomPaint),
      ),
    )
    .any((paint) => paint.foregroundPainter != null);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  Future<void> pump(WidgetTester tester, List<Widget> children) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      );

  testWidgets('Tab reaches each enabled control in order and skips disabled', (
    tester,
  ) async {
    await pump(tester, [
      DesktopIconButton(
        key: const Key('first'),
        icon: Icons.add,
        tooltip: 'Add',
        onPressed: () {},
      ),
      const DesktopIconButton(
        key: Key('disabled'),
        icon: Icons.remove,
        tooltip: 'Remove',
        onPressed: null,
      ),
      DesktopPillButton(
        key: const Key('pill'),
        label: 'Save',
        onPressed: () {},
      ),
    ]);

    expect(_ringShown(tester, find.byKey(const Key('first'))), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_ringShown(tester, find.byKey(const Key('first'))), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_ringShown(tester, find.byKey(const Key('first'))), isFalse);
    expect(_ringShown(tester, find.byKey(const Key('disabled'))), isFalse);
    expect(_ringShown(tester, find.byKey(const Key('pill'))), isTrue);
  });

  testWidgets('Enter and Space activate the focused control', (tester) async {
    var presses = 0;
    await pump(tester, [
      DesktopPillButton(label: 'Save', onPressed: () => presses++),
    ]);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(presses, 2);
  });

  testWidgets('a hover surface with a tap is focusable and activates', (
    tester,
  ) async {
    var taps = 0;
    await pump(tester, [
      DesktopHoverSurface(
        onTap: () => taps++,
        padding: const EdgeInsets.all(8),
        child: const Text('Row'),
      ),
    ]);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('a mouse click does not take focus or draw the ring', (
    tester,
  ) async {
    var presses = 0;
    await pump(tester, [
      DesktopPillButton(label: 'Save', onPressed: () => presses++),
    ]);

    await tester.tap(find.byType(DesktopPillButton));
    await tester.pump();

    expect(presses, 1);
    expect(_ringShown(tester, find.byType(DesktopPillButton)), isFalse);
  });

  testWidgets('controls expose their role, label and state to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, [
      DesktopIconButton(icon: Icons.add, tooltip: 'Add', onPressed: () {}),
      DesktopPillButton(label: 'Save', onPressed: () {}),
      DesktopSegmented<int>(
        segments: const [(1, 'Grid', null), (2, 'List', null)],
        value: 2,
        onChanged: (_) {},
      ),
    ]);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Add')),
      isSemantics(
        label: 'Add',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Save')),
      isSemantics(
        label: 'Save',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('List')),
      isSemantics(label: 'List', isButton: true, isSelected: true),
    );
    semantics.dispose();
  });
}
