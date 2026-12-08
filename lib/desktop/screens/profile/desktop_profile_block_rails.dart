import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_series_tile.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';

/// Profile blocks on desktop: carousels a mouse can page, and grids of desktop cover cards.
class DesktopProfileBlockRails extends ProfileBlockRails {
  static const double _coverWidth = 130;
  static const double _gridSpacing = 18;
  static const double _gridRunSpacing = 22;
  static const double _titleRowHeight = 40;

  const DesktopProfileBlockRails();

  @override
  double get gutter => 0;

  @override
  double get blockGap => DesktopTokens.sectionGap;

  @override
  double get columnGap => 32;

  @override
  Widget heading(
    BuildContext context,
    String title, {
    VoidCallback? onViewAll,
  }) => DesktopSectionTitle(
    title: title,
    // As tall as a carousel's paging buttons, so headings side by side line up.
    trailing: SizedBox(
      height: _titleRowHeight,
      child: onViewAll == null
          ? null
          : Center(
              widthFactor: 1,
              child: DesktopPillButton(
                label: LocalizationService().translate('view_all'),
                onPressed: onViewAll,
              ),
            ),
    ),
  );

  static String? _caption(ProfileSeriesItem item) =>
      item.caption ?? (item.rank == null ? null : '#${item.rank}');

  @override
  Widget seriesRow(
    BuildContext context, {
    required String title,
    required List<ProfileSeriesItem> items,
    required String heroScope,
    Widget? description,
    VoidCallback? onViewAll,
  }) {
    final textArea = DesktopCoverCard.textAreaHeight(context);
    return DesktopCarousel(
      title: title,
      subtitle: description == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: description,
            ),
      onViewAll: onViewAll,
      itemCount: items.length,
      itemWidth: _coverWidth,
      stretch: true,
      itemHeight: (width) => width * 1.5 + textArea,
      itemBuilder: (context, i) => DesktopCoverCard(
        series: items[i].series,
        prefetch: getIt<SeriesService>().prefetchSeries,
        heroTag: '${heroScope}_$i',
        caption: _caption(items[i]),
        showRating: false,
      ),
    );
  }

  @override
  Widget seriesGrid(
    BuildContext context, {
    required List<ProfileSeriesItem> items,
    required String heroScope,
  }) {
    return DerivedLayoutBuilder<int>(
      derive: (constraints) =>
          ((constraints.maxWidth + _gridSpacing) / (_coverWidth + _gridSpacing))
              .floor()
              .clamp(1, 1 << 10),
      builder: (context, columns) => Column(
        children: [
          for (var row = 0; row * columns < items.length; row++) ...[
            if (row > 0) const SizedBox(height: _gridRunSpacing),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < columns; col++) ...[
                  if (col > 0) const SizedBox(width: _gridSpacing),
                  Expanded(
                    child: row * columns + col < items.length
                        ? DesktopCoverCard(
                            series: items[row * columns + col].series,
                            prefetch: getIt<SeriesService>().prefetchSeries,
                            heroTag: '${heroScope}_${row * columns + col}',
                            caption: _caption(items[row * columns + col]),
                            showRating: false,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget activityRail(
    BuildContext context, {
    required String title,
    required List<ActivityCard> cards,
    VoidCallback? onViewAll,
  }) => DesktopCarousel(
    title: title,
    onViewAll: onViewAll,
    itemCount: cards.length,
    itemWidth: _coverWidth,
    stretch: true,
    itemHeight: (width) => ActivityRailTile.heightFor(context, width),
    itemBuilder: (context, i) => ActivityRailTile(card: cards[i]),
  );
}
