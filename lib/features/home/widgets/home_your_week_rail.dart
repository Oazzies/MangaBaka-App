import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_card.dart';

/// What the user's own series bring out in the coming days; gone when that is nothing.
class HomeYourWeekRail extends StatelessWidget {
  final UpcomingData data;
  final List<UpcomingRelease> releases;
  final bool loading;
  final VoidCallback onOpenCalendar;
  final ValueChanged<UpcomingRelease> onOpenRelease;

  const HomeYourWeekRail({
    super.key,
    required this.data,
    required this.releases,
    required this.loading,
    required this.onOpenCalendar,
    required this.onOpenRelease,
  });

  @override
  Widget build(BuildContext context) {
    if (!loading && releases.isEmpty) return const SizedBox.shrink();
    final skeleton = releases.isEmpty;
    return HomeRailFrame(
      title: LocalizationService().translate('home_your_week'),
      onViewAll: onOpenCalendar,
      height: UpcomingReleaseCard.heightOf(context),
      skeleton: skeleton,
      itemCount: skeleton ? HomeRail.skeletonCount : releases.length,
      coverUrls: [for (final r in releases) data.coverFor(r.work) ?? ''],
      itemBuilder: (context, i) => skeleton
          ? const UpcomingReleaseCardSkeleton()
          : MbEntrance(
              index: i,
              child: UpcomingReleaseCard(
                data: data,
                release: releases[i],
                own: true,
                onTap: () => onOpenRelease(releases[i]),
              ),
            ),
    );
  }
}
