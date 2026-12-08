import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/theme/palette/color_math.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// Paints a keyboard focus ring inside [child]'s bounds, so it never moves layout or gets clipped.
///
/// With [visible] null the ring follows the nearest enclosing [Focus], for content whose tap
/// target is an ancestor it does not own.
class FocusRing extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  /// The colour the ring sits on; the page background when null or translucent.
  final Color? fill;
  final bool? visible;

  const FocusRing({
    super.key,
    required this.child,
    required this.borderRadius,
    this.fill,
    this.visible,
  });

  static const double width = 2;

  static bool shows(FocusNode? node) =>
      node != null &&
      node.hasPrimaryFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  static Color colorOn(MbPalette colors, Color? fill) {
    final under = Color.alphaBlend(
      fill ?? colors.background,
      colors.background,
    );
    if (ColorMath.contrast(colors.accent, under) >= 3) return colors.accent;
    // On an accent fill a darkened accent barely shows; the fill's own text colour does.
    return ColorMath.onColor(under);
  }

  @override
  Widget build(BuildContext context) {
    final show = visible ?? shows(Focus.maybeOf(context));
    return CustomPaint(
      foregroundPainter: show
          ? _FocusRingPainter(
              color: colorOn(context.colors, fill),
              borderRadius: borderRadius,
            )
          : null,
      child: child,
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  final Color color;
  final BorderRadius borderRadius;

  const _FocusRingPainter({required this.color, required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    const inset = FocusRing.width / 2;
    final rrect = borderRadius.toRRect(Offset.zero & size).deflate(inset);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = FocusRing.width,
    );
  }

  @override
  bool shouldRepaint(_FocusRingPainter old) =>
      old.color != color || old.borderRadius != borderRadius;
}
