import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/cover_preloader.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class HomeRail extends StatelessWidget {
  /// Null while the title itself is still loading.
  final String? title;
  final List<Series> series;
  final bool loading;

  final VoidCallback? onViewAll;

  const HomeRail({
    super.key,
    required this.title,
    required this.series,
    this.loading = false,
    this.onViewAll,
  });

  static const double coverWidth = 118;
  static const double gap = 12;

  /// Fills the widest Home, which is capped at 800.
  static const int skeletonCount = 7;

  static const double _titleSize = 13;
  static const double _titleLine = 1.25;

  @override
  Widget build(BuildContext context) {
    if (!loading && series.isEmpty) return const SizedBox.shrink();
    final skeleton = series.isEmpty;

    return HomeRailFrame(
      title: title,
      onViewAll: onViewAll,
      height:
          coverWidth * 1.5 +
          10 +
          MediaQuery.textScalerOf(context).scale(_titleSize) * _titleLine * 2,
      skeleton: skeleton,
      itemCount: skeleton ? skeletonCount : series.length,
      coverUrls: [for (final s in series) s.coverUrl],
      itemBuilder: (context, i) => skeleton
          ? const _RailSkeleton()
          : MbEntrance(
              index: i,
              child: _RailCard(series: series[i]),
            ),
    );
  }
}

/// The header, height and spacing every Home rail shares, loading or loaded.
class HomeRailFrame extends StatelessWidget {
  final String? title;
  final VoidCallback? onViewAll;
  final double height;
  final bool skeleton;
  final int itemCount;
  final double itemWidth;
  final List<String> coverUrls;
  final IndexedWidgetBuilder itemBuilder;

  /// What the arrow, unknown until the title is, will take.
  static const double _actionHeight = 40;

  const HomeRailFrame({
    super.key,
    required this.title,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.onViewAll,
    this.skeleton = false,
    this.itemWidth = HomeRail.coverWidth,
    this.coverUrls = const [],
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MbSectionHeader(
        title: title,
        onAction: onViewAll,
        trailing: title == null ? const SizedBox(height: _actionHeight) : null,
      ),
      SizedBox(
        height: height,
        child: CoverPreloader(
          urls: coverUrls,
          itemExtent: itemWidth + HomeRail.gap,
          coverWidth: itemWidth,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: skeleton ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.horizontalPadding,
            ),
            itemCount: itemCount,
            separatorBuilder: (_, _) => const SizedBox(width: HomeRail.gap),
            itemBuilder: itemBuilder,
          ),
        ),
      ),
      const SizedBox(height: 24),
    ],
  );
}

class _RailCard extends StatelessWidget {
  final Series series;

  const _RailCard({required this.series});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: HomeRail.coverWidth,
      child: MbTappable(
        pressedScale: 0.95,
        onTap: () => Navigator.of(
          context,
        ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MbCover(
              url: series.coverUrl,
              width: HomeRail.coverWidth,
              memCacheWidth: WidgetUtils.decodeWidth(
                context,
                HomeRail.coverWidth,
              ),
              blurred: WidgetUtils.isRatingBlurred(series.contentRating),
            ),
            const SizedBox(height: 8),
            Text(
              series.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                color: context.colors.text,
                fontSize: HomeRail._titleSize,
                fontWeight: FontWeight.w600,
                height: HomeRail._titleLine,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: HomeRail.coverWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MbSkeleton(
          width: HomeRail.coverWidth,
          height: HomeRail.coverWidth * 1.5,
          radius: 14,
        ),
        const SizedBox(height: 8),
        MbSkeleton.line(context, fontSize: HomeRail._titleSize),
        MbSkeleton.line(
          context,
          fontSize: HomeRail._titleSize,
          widthFactor: 0.6,
        ),
      ],
    ),
  );
}
