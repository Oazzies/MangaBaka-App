import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

String yearInReviewTitle(int year) => LocalizationService()
    .translate('year_in_review')
    .replaceAll('{year}', '$year');

/// Opens the review of [year].
class YearInReviewTile extends StatelessWidget {
  final int year;
  final VoidCallback onTap;

  /// In the accent colour, for the weeks it is news.
  final bool featured;

  const YearInReviewTile({
    super.key,
    required this.year,
    required this.onTap,
    this.featured = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foreground = featured ? c.onAccent : c.text;
    final radius = BorderRadius.circular(AppConstants.largeRadius);
    return Material(
      color: featured ? c.accent : c.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: featured ? 20 : 16,
          ),
          child: Row(
            children: [
              Icon(Icons.insights_rounded, color: foreground, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  yearInReviewTitle(year).toUpperCase(),
                  style: AppTypography.display(
                    color: foreground,
                    fontSize: featured ? 20 : 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.chevron_right_rounded, color: foreground, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
