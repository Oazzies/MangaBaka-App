import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/conflict_fields.dart';

class ConflictCard extends StatelessWidget {
  final ImportReview review;
  final ImportRow row;
  final String sourceName;

  const ConflictCard({
    super.key,
    required this.review,
    required this.row,
    required this.sourceName,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final series = row.series!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Column(
        children: [
          Row(
            children: [
              MbCover(
                url: series.coverUrl,
                width: 40,
                radius: 8,
                memCacheWidth: 120,
                blurred: WidgetUtils.isRatingBlurred(series.contentRating),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  series.getDisplayTitle(
                    SettingsManager().defaultTitleLanguage,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: c.text,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedScale(
                scale: row.isResolved ? 1 : 0,
                duration: AppMotion.base,
                curve: AppMotion.overshoot,
                child: Icon(Icons.check_circle_rounded, color: c.accent),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ConflictFields(review: review, row: row, sourceName: sourceName),
        ],
      ),
    );
  }
}
