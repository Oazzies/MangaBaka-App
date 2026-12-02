import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

enum SmokeLayout { mobile, desktop }

/// One device shape the app must render on without an error or an overflow.
class FormFactor {
  final String name;
  final Size size;
  final double dpr;
  final double textScale;

  /// Logical pixels a notch or camera cut-out takes from each side in landscape.
  final double sideInset;
  final SmokeLayout layout;

  const FormFactor(
    this.name,
    this.size,
    this.dpr, {
    this.textScale = 1,
    this.sideInset = 0,
    this.layout = SmokeLayout.mobile,
  });

  /// Tablets run as a mobile platform: they never get the desktop layer.
  void apply(WidgetTester tester) {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = size * dpr;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    if (sideInset > 0) {
      final inset = FakeViewPadding(
        left: sideInset * dpr,
        right: sideInset * dpr,
      );
      tester.view.padding = inset;
      tester.view.viewPadding = inset;
    }
    DesktopLayout.debugOverride = layout == SmokeLayout.desktop;
  }

  static void reset(WidgetTester tester) {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    DesktopLayout.debugOverride = null;
  }
}

const formFactors = [
  FormFactor('phone portrait', Size(390, 844), 3),
  FormFactor('phone portrait, text 1.3', Size(390, 844), 3, textScale: 1.3),
  FormFactor('phone landscape', Size(844, 390), 3, sideInset: 47),
  FormFactor(
    'phone landscape, text 1.3',
    Size(844, 390),
    3,
    sideInset: 47,
    textScale: 1.3,
  ),
  FormFactor('tablet portrait', Size(820, 1180), 2),
  FormFactor('tablet landscape', Size(1180, 820), 2),
  FormFactor(
    'desktop 1000x700',
    Size(1000, 700),
    1,
    layout: SmokeLayout.desktop,
  ),
  FormFactor(
    'desktop 1920x1080',
    Size(1920, 1080),
    1,
    layout: SmokeLayout.desktop,
  ),
];
