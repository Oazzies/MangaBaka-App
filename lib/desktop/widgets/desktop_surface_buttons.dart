import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';

const double _disabledAlpha = 0.35;

class DesktopIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double size;
  final bool filled;

  /// For a button without a [tooltip]; an icon alone gives a screen reader nothing to say.
  final String? semanticLabel;

  const DesktopIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.size = 20,
    this.filled = false,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final idle = filled
        ? context.colors.surfaceRaised
        : context.colors.surface.withValues(alpha: 0);
    final fg = color ?? context.colors.text;
    return DesktopHoverSurface(
      onTap: onPressed,
      tooltip: tooltip,
      semanticLabel: semanticLabel ?? tooltip,
      idleColor: idle,
      hoverColor: !enabled
          ? idle
          : filled
          ? context.colors.border
          : context.colors.surfaceRaised,
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      padding: const EdgeInsets.all(10),
      child: Icon(
        icon,
        size: size,
        color: enabled ? fg : fg.withValues(alpha: _disabledAlpha),
      ),
    );
  }
}

class DesktopPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;

  final bool danger;
  final Widget? trailing;
  final String? tooltip;

  static Color dangerColor(MbPalette c) => c.error.withValues(alpha: 0.16);
  static Color dangerHoverColor(MbPalette c) => c.error.withValues(alpha: 0.28);

  const DesktopPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.primary = false,
    this.danger = false,
    this.trailing,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final base = danger
        ? context.colors.error
        : primary
        ? context.colors.onAccent
        : context.colors.text;
    final dimFill = primary && !danger && !enabled;
    final fg = enabled || dimFill
        ? base
        : base.withValues(alpha: _disabledAlpha);
    final idle = danger
        ? dangerColor(context.colors)
        : primary
        ? context.colors.accent.withValues(
            alpha: dimFill ? _disabledAlpha : 1,
          )
        : context.colors.surfaceRaised;
    return DesktopHoverSurface(
      onTap: onPressed,
      tooltip: tooltip,
      semanticLabel: label,
      idleColor: idle,
      hoverColor: !enabled
          ? idle
          : danger
          ? dangerHoverColor(context.colors)
          : primary
          ? context.colors.hoverOf(context.colors.accent)
          : context.colors.border,
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.display(color: fg, fontSize: 12.5),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}
