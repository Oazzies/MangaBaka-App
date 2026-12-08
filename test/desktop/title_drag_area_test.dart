import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_title_bar.dart';

const _channel = MethodChannel('window_manager');

List<String> _recordCalls(WidgetTester tester, {bool maximizable = true}) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
    call,
  ) async {
    calls.add(call.method);
    return switch (call.method) {
      'isMaximized' || 'isFullScreen' => false,
      'isMaximizable' => maximizable,
      _ => null,
    };
  });
  return calls;
}

/// A button under the bar, as page headers have, with the drag area laid over it.
Future<void> _pumpBar(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SizedBox(
        height: 54,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const ValueKey('under'),
                onPressed: () {},
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            const Positioned.fill(child: TitleDragArea()),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _doubleClick(
  WidgetTester tester,
  Offset at, {
  int buttons = kPrimaryButton,
}) async {
  for (var i = 0; i < 2; i++) {
    final gesture = await tester.startGesture(
      at,
      kind: PointerDeviceKind.mouse,
      buttons: buttons,
    );
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  const empty = Offset(400, 27);

  testWidgets('a primary double-click maximizes', (tester) async {
    final calls = _recordCalls(tester);
    await _pumpBar(tester);

    await _doubleClick(tester, empty);

    expect(calls, contains('maximize'));
  });

  testWidgets('a secondary double-click does nothing', (tester) async {
    final calls = _recordCalls(tester);
    await _pumpBar(tester);

    await _doubleClick(tester, empty, buttons: kSecondaryButton);

    expect(calls, isNot(contains('maximize')));
  });

  testWidgets('a window that cannot maximize ignores double-clicks', (
    tester,
  ) async {
    final calls = _recordCalls(tester, maximizable: false);
    await _pumpBar(tester);

    await _doubleClick(tester, empty);

    expect(calls, isNot(contains('maximize')));
  });

  testWidgets('pressing a control under the bar never drags the window', (
    tester,
  ) async {
    final calls = _recordCalls(tester);
    await _pumpBar(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('under'))),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.up();
    await tester.pump();

    expect(calls, isNot(contains('startDragging')));

    final empty2 = await tester.startGesture(
      empty,
      kind: PointerDeviceKind.mouse,
    );
    await empty2.moveBy(const Offset(30, 0));
    await empty2.up();
    expect(calls, contains('startDragging'));
  });
}
