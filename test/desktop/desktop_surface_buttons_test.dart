import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:shared_preferences/shared_preferences.dart';

Color? _surfaceColor(WidgetTester tester, Finder button) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: button, matching: find.byType(AnimatedContainer)),
  );
  return (box.decoration! as BoxDecoration).color;
}

Future<void> _hover(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  Future<void> pump(WidgetTester tester, Widget button) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Center(child: button)),
    ),
  );

  testWidgets('a disabled pill dims its label and ignores hover', (
    tester,
  ) async {
    await pump(tester, const DesktopPillButton(label: 'Syncing'));
    final pill = find.byType(DesktopPillButton);
    final idle = _surfaceColor(tester, pill);

    final label = tester.widget<Text>(find.text('SYNCING'));
    expect(label.style!.color!.a, closeTo(0.35, 0.01));

    await _hover(tester, pill);
    expect(_surfaceColor(tester, pill), idle);
  });

  testWidgets('a disabled primary pill dims its fill, not its label', (
    tester,
  ) async {
    await pump(tester, const DesktopPillButton(label: 'Import', primary: true));
    final pill = find.byType(DesktopPillButton);

    expect(_surfaceColor(tester, pill)!.a, closeTo(0.35, 0.01));
    expect(tester.widget<Text>(find.text('IMPORT')).style!.color!.a, 1);
  });

  testWidgets('an enabled pill still lights up on hover', (tester) async {
    await pump(tester, DesktopPillButton(label: 'Sync', onPressed: () {}));
    final pill = find.byType(DesktopPillButton);
    final idle = _surfaceColor(tester, pill);

    final label = tester.widget<Text>(find.text('SYNC'));
    expect(label.style!.color!.a, 1);

    await _hover(tester, pill);
    expect(_surfaceColor(tester, pill), isNot(idle));
  });

  testWidgets('a disabled icon button dims its icon and ignores hover', (
    tester,
  ) async {
    await pump(
      tester,
      const DesktopIconButton(icon: Icons.refresh, onPressed: null),
    );
    final button = find.byType(DesktopIconButton);
    final idle = _surfaceColor(tester, button);

    expect(
      tester.widget<Icon>(find.byType(Icon)).color!.a,
      closeTo(0.35, 0.01),
    );

    await _hover(tester, button);
    expect(_surfaceColor(tester, button), idle);
  });
}
