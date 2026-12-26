import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The cover beside everything known about the #1 series, loading or loaded.
class DesktopFeaturedLayout extends StatelessWidget {
  final Widget cover;
  final Widget info;

  const DesktopFeaturedLayout({
    super.key,
    required this.cover,
    required this.info,
  });

  static const double maxCover = 200;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    delegate: _FeaturedLayout(),
    children: [
      LayoutId(id: _FeaturedSlot.cover, child: cover),
      LayoutId(id: _FeaturedSlot.info, child: info),
    ],
  );
}

enum _FeaturedSlot { cover, info }

class _FeaturedLayout extends MultiChildLayoutDelegate {
  static const double _gap = 24;

  @override
  void performLayout(Size size) {
    final coverWidth = (size.width * 0.36).clamp(
      90.0,
      DesktopFeaturedLayout.maxCover,
    );
    layoutChild(
      _FeaturedSlot.cover,
      BoxConstraints(maxWidth: coverWidth, maxHeight: size.height),
    );
    positionChild(_FeaturedSlot.cover, Offset.zero);
    final infoLeft = coverWidth + _gap;
    layoutChild(
      _FeaturedSlot.info,
      BoxConstraints.tight(
        Size(math.max(0, size.width - infoLeft), size.height),
      ),
    );
    positionChild(_FeaturedSlot.info, Offset(infoLeft, 0));
  }

  @override
  bool shouldRelayout(_FeaturedLayout oldDelegate) => false;
}
