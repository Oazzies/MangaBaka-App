import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';

import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets(
    'Ctrl+F on the stacks hub focuses its own search field',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(desktopApp());
      await settle(tester);
      Navigator.of(
        tester.element(find.byType(DesktopHomeScreen)),
      ).push(MaterialPageRoute(builder: (_) => const StacksHubScreen()));
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(find.byType(StacksHubScreen).hitTestable(), findsOneWidget);
      final field = find.descendant(
        of: find.widgetWithText(
          TextField,
          LocalizationService().translate('stacks_search'),
        ),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await disposeApp(tester);
    },
    skip: !DesktopLayout.isDesktopPlatform,
  );
}
