import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';

/// The opened list slides in over the lists, which keep their place underneath.
class LibraryListsPhoneLayout extends StatelessWidget {
  static const double _parallax = 0.25;

  final Animation<double> slide;
  final Widget lists;
  final Widget? detail;

  const LibraryListsPhoneLayout({
    super.key,
    required this.slide,
    required this.lists,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: slide,
    builder: (context, _) {
      final t = slide.status == AnimationStatus.reverse
          ? AppMotion.exit.transform(slide.value)
          : AppMotion.enter.transform(slide.value);
      return Stack(
        fit: StackFit.expand,
        children: [
          Visibility(
            visible: t < 1,
            maintainState: true,
            child: ExcludeFocus(
              excluding: t > 0,
              child: IgnorePointer(
                ignoring: t > 0,
                child: FractionalTranslation(
                  translation: Offset(-_parallax * t, 0),
                  child: lists,
                ),
              ),
            ),
          ),
          if (t > 0 && t < 1)
            IgnorePointer(
              child: ColoredBox(
                color: FixedColors.dim.withValues(alpha: 0.3 * t),
              ),
            ),
          if (detail != null && t > 0)
            FractionalTranslation(
              translation: Offset(1 - t, 0),
              child: detail,
            ),
        ],
      );
    },
  );
}
