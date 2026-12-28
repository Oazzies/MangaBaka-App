import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// The button a page grows out of, and shrinks back into.
class ExpandSource {
  final BuildContext _context;

  /// What stands on the button, drawn over the page until that has taken its place.
  final Widget face;
  final Color color;
  final double radius;

  const ExpandSource(
    this._context, {
    required this.face,
    required this.color,
    required this.radius,
  });

  /// Null once the button is gone, scrolled away or on a tab that is not open.
  Rect? rectIn(NavigatorState navigator) {
    if (!_context.mounted || !Visibility.of(_context)) return null;
    final button = _context.findRenderObject();
    final space = navigator.context.findRenderObject();
    if (button is! RenderBox || space is! RenderBox) return null;
    if (!button.attached || !button.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      button.getTransformTo(space),
      Offset.zero & button.size,
    );
    return rect.overlaps(Offset.zero & space.size) ? rect : null;
  }
}

/// Grows a page out of [source]. Fades instead when there is nothing to grow from.
class ExpandRoute<T> extends PageRouteBuilder<T> {
  final ExpandSource source;

  final ValueNotifier<Rect?> _from = ValueNotifier(null);

  ExpandRoute({required Widget page, required this.source})
    : super(
        pageBuilder: (_, _, _) => page,
        transitionDuration: AppMotion.slow,
        reverseTransitionDuration: AppMotion.slow,
      );

  @override
  TickerFuture didPush() {
    _from.value = source.rectIn(navigator!);
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    // The screen below is only laid out again from this frame on, and may have turned meanwhile.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (navigator case final navigator?) {
        _from.value = source.rectIn(navigator);
      }
    });
    return super.didPop(result);
  }

  @override
  void dispose() {
    _from.dispose();
    super.dispose();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: Listenable.merge([animation, _from]),
      child: child,
      builder: (context, page) => _Expansion(
        t: AppMotion.emphasized.transform(animation.value),
        from: still ? null : _from.value,
        source: source,
        page: page!,
      ),
    );
  }
}

class _Expansion extends StatelessWidget {
  final double t;
  final Rect? from;
  final ExpandSource source;
  final Widget page;

  const _Expansion({
    required this.t,
    required this.from,
    required this.source,
    required this.page,
  });

  static const double _faceGone = 0.35;
  static const double _pageShown = 0.7;

  @override
  // responsive-ok: the page is passed in, so a resize only builds the frame around it again
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final full = Offset.zero & constraints.biggest;
      final from = this.from;
      final rect = Rect.lerp(from ?? full, full, t)!;
      final scale = rect.width / full.width;
      final face = math.max(0.0, 1 - t / _faceGone);
      final cover = math.max(0.0, 1 - t / _pageShown);
      return Opacity(
        opacity: from == null ? t : 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: ColoredBox(
                color: FixedColors.dim.withValues(alpha: t * 0.35),
              ),
            ),
            ClipRRect(
              clipper: _RectClipper(
                RRect.fromRectAndRadius(
                  rect,
                  Radius.circular(from == null ? 0 : source.radius * (1 - t)),
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: context.colors.background),
                  Transform(
                    transform: Matrix4.identity()
                      ..translateByDouble(rect.left, rect.top, 0, 1)
                      ..scaleByDouble(scale, scale, 1, 1),
                    child: page,
                  ),
                  if (from != null && cover > 0)
                    // A cover that clears, not a page that fades in: that would need a layer of
                    // its own for the whole screen in every frame.
                    IgnorePointer(
                      child: ColoredBox(
                        color: source.color.withValues(alpha: cover),
                      ),
                    ),
                  if (from != null && face > 0)
                    Positioned.fromRect(
                      rect: rect.topLeft & from.size,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: Opacity(
                            opacity: face,
                            child: Material(
                              type: MaterialType.transparency,
                              child: source.face,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _RectClipper extends CustomClipper<RRect> {
  final RRect rect;

  const _RectClipper(this.rect);

  @override
  RRect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClipper old) => old.rect != rect;
}
