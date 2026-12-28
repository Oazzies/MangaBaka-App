import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';

/// Opens a search field out of the icon it was behind.
class SearchUnfold extends StatelessWidget {
  final bool fromLeft;
  final bool fades;
  final Widget child;

  const SearchUnfold({
    super.key,
    this.fromLeft = false,
    this.fades = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.base,
    curve: AppMotion.enter,
    child: child,
    builder: (context, t, child) => ClipPath(
      clipper: _UnfoldClipper(t, fromLeft: fromLeft),
      child: fades ? Opacity(opacity: t, child: child) : child,
    ),
  );
}

/// A clip rather than a growing box, so the field is laid out once, at its full width.
class _UnfoldClipper extends CustomClipper<Path> {
  final double t;
  final bool fromLeft;

  const _UnfoldClipper(this.t, {required this.fromLeft});

  @override
  Path getClip(Size size) {
    // Whole once it is open: the field's focus border is as wide as the field.
    if (t == 1) return Path()..addRect(Offset.zero & size);
    final width = size.height + (size.width - size.height) * t;
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(fromLeft ? 0 : size.width - width, 0, width, size.height),
        Radius.circular(size.height / 2),
      ),
    );
  }

  @override
  bool shouldReclip(_UnfoldClipper old) =>
      old.t != t || old.fromLeft != fromLeft;
}
