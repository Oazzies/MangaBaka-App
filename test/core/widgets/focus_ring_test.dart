import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/palette/color_math.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

void main() {
  for (final (name, palette) in [
    ('dark', ThemePresets.fallback.dark!),
    ('light', ThemePresets.fallback.light!),
  ]) {
    test('$name: the ring is the accent on the page background', () {
      expect(FocusRing.colorOn(palette, null), palette.accent);
    });

    test('$name: on an accent fill the ring stands out clearly', () {
      final ring = FocusRing.colorOn(palette, palette.accent);
      expect(ColorMath.contrast(ring, palette.accent), greaterThan(4.5));
    });
  }
}
