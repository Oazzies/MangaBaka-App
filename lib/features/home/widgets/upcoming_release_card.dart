import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';

/// A release as Home's rails show it: its cover, the volume and the series.
class UpcomingReleaseCard extends StatelessWidget {
  final UpcomingData data;
  final UpcomingRelease release;
  final VoidCallback onTap;

  /// For a rail of the user's own series, which has no day tiles to say when.
  final bool own;

  const UpcomingReleaseCard({
    super.key,
    required this.data,
    required this.release,
    required this.onTap,
    this.own = false,
  });

  static const double coverHeight = HomeRail.coverWidth * 1.5;
  static const double _labelSize = 11;
  static const double _titleSize = 12.5;

  static double heightOf(BuildContext context) =>
      coverHeight +
      12 +
      MediaQuery.textScalerOf(context).scale(_labelSize + _titleSize) * 1.3;

  static String volume(UpcomingRelease release) {
    final volume = release.work.sequenceString;
    return volume.isEmpty
        ? release.work.subTitle
        : '${LocalizationService().translate('abbr_volume')} $volume';
  }

  static String dayAndVolume(UpcomingRelease release) => [
    if (UpcomingData.dayOf(release.work) case final day?)
      UpcomingDayLabel.relative(day, short: true),
    volume(release),
  ].where((part) => part.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) => SizedBox(
    width: HomeRail.coverWidth,
    child: MbTappable(
      pressedScale: 0.95,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UpcomingCover(
            data: data,
            work: release.work,
            width: HomeRail.coverWidth,
            markLibrary: !own,
          ),
          const SizedBox(height: 8),
          Text(
            (own ? dayAndVolume(release) : volume(release)).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.displayLabel(
              color: context.colors.accent,
              fontSize: _labelSize,
            ),
          ),
          Text(
            data.titleOf(release.work),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.text,
              fontSize: _titleSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class UpcomingReleaseCardSkeleton extends StatelessWidget {
  const UpcomingReleaseCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: HomeRail.coverWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MbSkeleton(
          width: HomeRail.coverWidth,
          height: UpcomingReleaseCard.coverHeight,
          radius: 14,
        ),
        const SizedBox(height: 8),
        MbSkeleton.line(
          context,
          fontSize: UpcomingReleaseCard._labelSize,
          widthFactor: 0.4,
        ),
        MbSkeleton.line(
          context,
          fontSize: UpcomingReleaseCard._titleSize,
          widthFactor: 0.9,
        ),
      ],
    ),
  );
}
