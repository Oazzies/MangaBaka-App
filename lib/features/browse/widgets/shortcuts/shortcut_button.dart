import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/shared/transitions/expand_route.dart';

class ShortcutButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final ValueChanged<ExpandSource> onPressed;

  /// Puts the label under the icon, for a button too narrow to hold them side by side.
  final bool stacked;

  static const double rowHeight = 56;
  static const double stackedHeight = 88;

  const ShortcutButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.stacked = false,
  });

  @override
  Widget build(BuildContext context) {
    final face = _ShortcutFace(label: label, icon: icon, stacked: stacked);
    final color = context.colors.surface;
    return Semantics(
      button: true,
      child: MbTappable(
        onTap: () => onPressed(
          ExpandSource(
            context,
            face: face,
            color: color,
            radius: AppConstants.cardRadius,
          ),
        ),
        pressedScale: 0.97,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          ),
          child: face,
        ),
      ),
    );
  }
}

class _ShortcutFace extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool stacked;

  const _ShortcutFace({
    required this.label,
    required this.icon,
    required this.stacked,
  });

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme(
      data: IconThemeData(color: context.colors.accent, size: 20),
      child: this.icon,
    );
    final label = Text(
      this.label.toUpperCase(),
      style: AppTypography.display(color: context.colors.text, fontSize: 13),
      overflow: TextOverflow.ellipsis,
      maxLines: stacked ? 2 : 1,
    );
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            icon,
            Flexible(child: label),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(child: label),
          Icon(
            Icons.chevron_right_rounded,
            color: context.colors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}
