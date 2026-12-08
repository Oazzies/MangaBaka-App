import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/tri_state_chip.dart';

class DesktopTriChip extends StatelessWidget {
  final String label;
  final TriState state;
  final ValueChanged<TriState> onChanged;

  const DesktopTriChip({
    super.key,
    required this.label,
    required this.state,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData? icon) = switch (state) {
      TriState.include => (
        context.colors.accent,
        context.colors.onAccent,
        Icons.check_rounded,
      ),
      TriState.exclude => (
        context.colors.error,
        context.colors.on(context.colors.error),
        Icons.remove_rounded,
      ),
      TriState.off => (
        context.colors.surface,
        context.colors.text.withValues(alpha: 0.82),
        null,
      ),
    };

    return DesktopHoverSurface(
      onTap: () => onChanged(switch (state) {
        TriState.off => TriState.include,
        TriState.include => TriState.exclude,
        TriState.exclude => TriState.off,
      }),
      onSecondaryTap: () => onChanged(
        state == TriState.exclude ? TriState.off : TriState.exclude,
      ),
      tooltip: LocalizationService().translate('tri_chip_hint'),
      semanticValue: switch (state) {
        TriState.include => LocalizationService().translate('included'),
        TriState.exclude => LocalizationService().translate('excluded'),
        TriState.off => null,
      },
      idleColor: bg,
      hoverColor: state == TriState.off
          ? context.colors.surfaceRaised
          : Color.lerp(bg, context.colors.text, 0.14),
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      padding: EdgeInsets.fromLTRB(icon == null ? 12 : 8, 6, 12, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTypography.sans(
              color: fg,
              fontSize: 12.5,
              fontWeight: state == TriState.off
                  ? FontWeight.w500
                  : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
