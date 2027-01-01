import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// Opens the history of a series from the series page's library card.
class SeriesHistoryRow extends StatelessWidget {
  final VoidCallback onTap;

  const SeriesHistoryRow({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      child: InkWell(
        key: const ValueKey('series_history_row'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  LocalizationService().translate('history').toUpperCase(),
                  style: AppTypography.displayLabel(
                    color: c.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
