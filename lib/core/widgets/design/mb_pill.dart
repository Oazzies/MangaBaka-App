import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class MbPill extends StatelessWidget {
  final String label;

  /// Null for a plain button, which a screen reader shouldn't call "not selected".
  final bool? selected;

  /// Filled like a selected pill, for a button that is no choice.
  final bool emphasized;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;

  final String? trailingText;

  final bool expand;

  /// The fill while selected, with what is written on it; the accent when null.
  final Color? color;
  final Color? onColor;

  const MbPill({
    super.key,
    required this.label,
    this.selected,
    this.emphasized = false,
    this.onTap,
    this.onLongPress,
    this.icon,
    this.trailingText,
    this.expand = false,
    this.color,
    this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    final filled = selected ?? emphasized;
    final fg = filled
        ? onColor ?? context.colors.onAccent
        : context.colors.text;
    final labelText = AnimatedDefaultTextStyle(
      duration: AppMotion.fast,
      curve: AppMotion.emphasized,
      style: AppTypography.display(color: fg, fontSize: 13),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    return Semantics(
      button: onTap != null || onLongPress != null,
      selected: selected,
      child: MbTappable(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.emphasized,
          decoration: BoxDecoration(
            color: filled
                ? color ?? context.colors.accent
                : context.colors.surfaceRaised,
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expand ? 10 : 18,
              vertical: 11,
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 7),
                ],
                // Loose and mainAxisSize.min, so it also works in a scroll strip's unbounded width.
                Flexible(child: labelText),
                if (trailingText != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    trailingText!,
                    style: AppTypography.display(
                      color: fg.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MbPillStrip extends StatelessWidget {
  final List<Widget> pills;
  final EdgeInsetsGeometry padding;
  final ScrollController? controller;

  const MbPillStrip({
    super.key,
    required this.pills,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppConstants.horizontalPadding,
    ),
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: controller,
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < pills.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            pills[i],
          ],
        ],
      ),
    );
  }
}
