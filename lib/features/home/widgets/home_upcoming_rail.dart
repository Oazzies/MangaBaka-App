import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/cover_preloader.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_card.dart';

part 'home_upcoming_tiles_part.dart';

/// A strip of release days: each opens with its date, then the volumes out that day.
class HomeUpcomingRail extends StatelessWidget {
  final UpcomingData data;
  final bool loading;

  /// Opens the whole calendar, at [day] when a day was tapped.
  final void Function({DateTime? day}) onOpenCalendar;
  final ValueChanged<UpcomingRelease> onOpenRelease;

  const HomeUpcomingRail({
    super.key,
    required this.data,
    required this.loading,
    required this.onOpenCalendar,
    required this.onOpenRelease,
  });

  static const int _perDay = 8;
  static const int _maxDays = 5;

  @override
  Widget build(BuildContext context) {
    final skeleton = loading && data.works.isEmpty;
    if (!skeleton && data.works.isEmpty) return const SizedBox.shrink();

    final items = skeleton ? const <_Item>[] : _items();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MbSectionHeader(
          title: LocalizationService().translate('upcoming_releases'),
          onAction: onOpenCalendar,
        ),
        SizedBox(
          height: UpcomingReleaseCard.heightOf(context),
          child: CoverPreloader(
            urls: [
              for (final i in items)
                i.release == null ? '' : data.coverFor(i.release!.work) ?? '',
            ],
            itemExtent: HomeRail.coverWidth + HomeRail.gap,
            coverWidth: HomeRail.coverWidth,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: skeleton ? const NeverScrollableScrollPhysics() : null,
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.horizontalPadding,
              ),
              itemCount: skeleton ? HomeRail.skeletonCount : items.length,
              separatorBuilder: (_, _) => const SizedBox(width: HomeRail.gap),
              itemBuilder: (context, i) => skeleton
                  ? (i == 0
                        ? const _DaySkeleton()
                        : const UpcomingReleaseCardSkeleton())
                  : MbEntrance(index: i, child: _tile(items[i])),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _tile(_Item item) {
    final release = item.release;
    if (release != null) {
      return UpcomingReleaseCard(
        data: data,
        release: release,
        onTap: () => onOpenRelease(release),
      );
    }
    final day = item.day!;
    return _DayTile(
      day: day,
      more: item.more,
      onTap: () => onOpenCalendar(day: day),
    );
  }

  /// The user's own series lead each day, then the most popular.
  List<_Item> _items() {
    final days = data.byDay(data.releases).where((d) => d.day != null);
    final items = <_Item>[];
    for (final (:day, :releases) in days.take(_maxDays)) {
      final ordered = [
        ...releases.where((r) => data.isInLibrary(r.work)),
        ...releases.where((r) => !data.isInLibrary(r.work)),
      ];
      items.add((day: day, release: null, more: null));
      for (final r in ordered.take(_perDay)) {
        items.add((day: null, release: r, more: null));
      }
      if (ordered.length > _perDay) {
        // The last loaded day may go on in the next page, so its rest is not counted.
        final complete = !data.hasMore || day != data.lastDay;
        final rest = ordered.length - _perDay;
        items.add((day: day, release: null, more: complete ? '+$rest' : ''));
      }
    }
    return items;
  }
}
