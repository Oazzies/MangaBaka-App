import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

const double _keyboard = 190;

const sidewaysPhones = [Size(915, 411), Size(760, 360)];

/// A phone on its side; the keyboard then takes half of what little height there is.
void turnSideways(WidgetTester tester, Size size) {
  DesktopLayout.debugOverride = false;
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = const FakeViewPadding(top: 24)
    ..viewPadding = const FakeViewPadding(top: 24);
  addTearDown(tester.view.reset);
}

void expectAboveKeyboard(
  WidgetTester tester,
  Finder finder, {
  double atLeast = 40,
}) => expect(
  tester.getTopLeft(finder).dy + atLeast,
  lessThan(tester.view.physicalSize.height - _keyboard),
);

/// Opens the keyboard for [field], which has to stay in view above it.
Future<void> typeSideways(
  WidgetTester tester,
  Finder field,
  String text,
) async {
  await tester.tap(field);
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.enterText(field, text);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);
  expectAboveKeyboard(tester, field);
}
