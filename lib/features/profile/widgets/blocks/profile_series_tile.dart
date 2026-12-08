import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// A series in a profile block: the owner's state as [caption], or its [rank] in a stack.
class ProfileSeriesItem {
  final Series series;
  final String? caption;
  final int? rank;

  const ProfileSeriesItem({required this.series, this.caption, this.rank});
}

/// Cover, title and caption; sized by its slot's width.
class ProfileSeriesTile extends StatelessWidget {
  static const double _titleSize = 13;
  static const double _captionSize = 12;

  final ProfileSeriesItem item;
  final double width;
  final String heroTag;

  const ProfileSeriesTile({
    super.key,
    required this.item,
    required this.width,
    required this.heroTag,
  });

  static double heightFor(BuildContext context, double width) {
    final s = MediaQuery.textScalerOf(context);
    return width * 1.5 +
        8 +
        s.scale(_titleSize) * 1.25 * 2 +
        4 +
        s.scale(_captionSize) * 1.3;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final series = item.series;
    final rank = item.rank;
    final caption = item.caption;
    return SizedBox(
      width: width,
      child: MbTappable(
        pressedScale: 0.95,
        onTap: () => Navigator.of(context).push(
          AppTransitions.slideUp(
            SeriesDetailScreen(series: series, heroTagPrefix: heroTag),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                MbCover(
                  url: series.coverUrl,
                  width: width,
                  memCacheWidth: WidgetUtils.decodeWidth(context, width),
                  blurred: WidgetUtils.isRatingBlurred(series.contentRating),
                ),
                if (rank != null)
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: FixedColors.imageBadge,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$rank',
                        style: AppTypography.sans(
                          color: FixedColors.onImage,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              series.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                color: c.text,
                fontSize: _titleSize,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.textMuted,
                  fontSize: _captionSize,
                  height: 1.3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
