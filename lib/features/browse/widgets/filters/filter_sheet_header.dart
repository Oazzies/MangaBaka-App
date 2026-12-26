import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_badge.dart';

/// Reset, the title with how many filters are set, and apply.
class FilterSheetHeader extends StatelessWidget {
  final int activeCount;
  final VoidCallback onReset;
  final VoidCallback onApply;

  const FilterSheetHeader({
    super.key,
    required this.activeCount,
    required this.onReset,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: onReset,
            style: TextButton.styleFrom(
              foregroundColor: context.colors.textMuted,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            child: Text(l10n.translate('reset').toUpperCase()),
          ),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    l10n.translate('filters').toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.display(
                      color: context.colors.text,
                      fontSize: 18,
                    ),
                  ),
                ),
                // Countable state takes the accent everywhere in the design system.
                if (activeCount > 0) ...[
                  const SizedBox(width: 8),
                  MbBadge.accent(label: '$activeCount'),
                ],
              ],
            ),
          ),
          MbTappable(
            pressedScale: 0.95,
            onTap: onApply,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: context.colors.accent,
                borderRadius: BorderRadius.circular(AppConstants.pillRadius),
              ),
              child: Text(
                l10n.translate('apply').toUpperCase(),
                style: AppTypography.display(
                  color: context.colors.onAccent,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
