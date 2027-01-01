import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';

void main() {
  testWidgets('a screen reader hears what a pill is and whether it is on', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MbPill(label: 'On', selected: true, onTap: () {}),
              MbPill(label: 'Off', selected: false, onTap: () {}),
              MbPill(label: 'Plain', trailingText: '3', onTap: () {}),
              MbPill(label: 'Loud', emphasized: true, onTap: () {}),
              const MbPill(label: 'Idle'),
            ],
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.text('ON')),
      matchesSemantics(
        label: 'ON',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('OFF')),
      matchesSemantics(
        label: 'OFF',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('PLAIN')),
      matchesSemantics(label: 'PLAIN\n3', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('LOUD')),
      matchesSemantics(label: 'LOUD', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('IDLE')),
      matchesSemantics(label: 'IDLE'),
    );
    handle.dispose();
  });

  testWidgets('an emphasized button looks like a pill that is on', (
    tester,
  ) async {
    Future<Decoration?> fill(MbPill pill) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: pill)));
      await tester.pumpAndSettle();
      return tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer))
          .decoration;
    }

    final on = await fill(const MbPill(label: 'A', selected: true));
    final off = await fill(const MbPill(label: 'A', selected: false));
    expect(await fill(const MbPill(label: 'A', emphasized: true)), on);
    expect(await fill(const MbPill(label: 'A')), off);
    expect(on, isNot(off));
  });
}
