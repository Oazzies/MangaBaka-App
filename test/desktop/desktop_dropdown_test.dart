import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_dropdown.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_menu_route.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

const _items = [
  DesktopDropdownItem(value: 1, label: 'One'),
  DesktopDropdownItem(value: 2, label: 'Two'),
];

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool showDropdown = true;

  void hideDropdown() => setState(() => showDropdown = false);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      children: [
        const SizedBox(height: 40),
        Align(
          alignment: Alignment.centerLeft,
          child: showDropdown
              ? DesktopDropdown<int>(
                  valueLabel: 'Pick',
                  items: _items,
                  selected: 1,
                  onSelected: (_) {},
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 2000),
      ],
    ),
  );
}

Future<void> _pumpPage(WidgetTester tester) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (call) async => call.method == 'isFullScreen' ? false : null,
  );
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppConstants.navigatorKey,
      builder: (context, child) => AppShortcuts(child: child!),
      home: const Scaffold(body: Text('home')),
    ),
  );
  AppConstants.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => const _Page()),
  );
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('PICK'));
  await tester.pump();
  expect(find.text('Two'), findsOneWidget);
}

void main() {
  testWidgets('Escape closes the menu and leaves the page open', (
    tester,
  ) async {
    await _pumpPage(tester);
    await _open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Two'), findsNothing);
    expect(find.byType(_Page), findsOneWidget);
  });

  testWidgets('scrolling under the menu closes it', (tester) async {
    await _pumpPage(tester);
    await _open(tester);

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(400, 400)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
    await tester.pump();

    expect(find.text('Two'), findsNothing);
  });

  testWidgets('the menu closes when its dropdown leaves the tree', (
    tester,
  ) async {
    await _pumpPage(tester);
    await _open(tester);

    tester.state<_PageState>(find.byType(_Page)).hideDropdown();
    await tester.pump();
    await tester.pump();

    expect(find.text('Two'), findsNothing);
    expect(find.byType(_Page), findsOneWidget);
  });

  testWidgets('closeAll pops only menus', (tester) async {
    await _pumpPage(tester);
    await _open(tester);

    DesktopMenuRoute.closeAll(tester.element(find.byType(_Page)));
    await tester.pump();

    expect(find.text('Two'), findsNothing);
    expect(find.byType(_Page), findsOneWidget);
  });
}
