import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pressable.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';

class MbPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  final IconData? trailingIcon;
  final bool expand;
  final bool busy;

  const MbPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.expand = true,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = onPressed != null && !busy
        ? context.colors.accent
        : context.colors.accent.withValues(alpha: 0.35);

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          MbSpinner(size: 16, strokeWidth: 2, color: context.colors.onAccent)
        else if (icon != null)
          Icon(icon, size: 18, color: context.colors.onAccent),
        if (busy || icon != null) const SizedBox(width: 10),
        Flexible(
          child: Text(
            label.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: AppTypography.display(
              color: context.colors.onAccent,
              fontSize: 15,
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 10),
          Icon(trailingIcon, size: 18, color: context.colors.onAccent),
        ],
      ],
    );

    return MbPressable(
      onPressed: onPressed,
      busy: busy,
      fill: bg,
      ringInset: 3,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.emphasized,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: row,
      ),
    );
  }
}

class MbSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  /// Switched off for a moment: unlike without [onPressed], the keyboard stays on it.
  final bool busy;

  const MbSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = onPressed != null && !busy
        ? context.colors.text
        : context.colors.text.withValues(alpha: 0.38);
    final bg = context.colors.surfaceRaised;
    return MbPressable(
      onPressed: onPressed,
      busy: busy,
      fill: bg,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: AppTypography.display(
                  color: foreground,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
