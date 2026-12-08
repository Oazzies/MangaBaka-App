import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_dropdown.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

const _items = [
  DesktopDropdownItem(value: 1, label: 'One'),
  DesktopDropdownItem(value: 2, label: 'Two'),
  DesktopDropdownItem(value: 3, label: 'Three'),
];

bool _focused(WidgetTester tester, String text) =>
    Focus.of(tester.element(find.text(text))).hasPrimaryFocus;

Future<List<int>> _pump(WidgetTester tester) async {
  final picked = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppConstants.navigatorKey,
      builder: (context, child) => AppShortcuts(child: child!),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: DesktopDropdown<int>(
            valueLabel: 'Pick',
            items: _items,
            selected: 2,
            onSelected: picked.add,
          ),
        ),
      ),
    ),
  );
  return picked;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Enter opens on the selected item, arrows move, Enter picks', (
    tester,
  ) async {
    final picked = await _pump(tester);

    await _key(tester, LogicalKeyboardKey.tab);
    expect(_focused(tester, 'PICK'), isTrue);

    await _key(tester, LogicalKeyboardKey.enter);
    expect(_focused(tester, 'Two'), isTrue);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(tester, 'Three'), isTrue);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(tester, 'One'), isTrue);

    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_focused(tester, 'Two'), isTrue);

    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);

    expect(picked, [1]);
    expect(find.text('Three'), findsNothing);
    expect(_focused(tester, 'PICK'), isTrue);
  });

  testWidgets('Space opens and Escape closes back to the trigger', (
    tester,
  ) async {
    final picked = await _pump(tester);

    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.space);
    expect(find.text('Three'), findsOneWidget);

    await _key(tester, LogicalKeyboardKey.escape);

    expect(find.text('Three'), findsNothing);
    expect(picked, isEmpty);
    expect(_focused(tester, 'PICK'), isTrue);
  });

  testWidgets('a menu opened with the mouse still answers the arrow keys', (
    tester,
  ) async {
    final picked = await _pump(tester);

    await tester.tap(find.text('PICK'));
    await tester.pumpAndSettle();
    expect(_focused(tester, 'Two'), isFalse);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(tester, 'Two'), isTrue);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.space);

    expect(picked, [3]);
    expect(find.text('Three'), findsNothing);
  });

  testWidgets('the trigger and items expose their state to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Pick')),
      isSemantics(label: 'Pick', isButton: true, isExpanded: false),
    );

    await tester.tap(find.text('PICK'));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.bySemanticsLabel('Pick')),
      isSemantics(label: 'Pick', isButton: true, isExpanded: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Two')),
      isSemantics(label: 'Two', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Three')),
      isSemantics(label: 'Three', isButton: true, isSelected: false),
    );
    semantics.dispose();
  });
}
