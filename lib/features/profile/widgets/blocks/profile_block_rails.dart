import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_series_tile.dart';

/// The parts of a profile block that differ on desktop: headings, rows that scroll sideways and
/// grids. Blocks draw everything else themselves.
abstract class ProfileBlockRails {
  const ProfileBlockRails();

  /// Inset of content that does not scroll sideways.
  double get gutter;

  double get blockGap;

  /// Between the two columns of a split block, on top of each column's [gutter].
  double get columnGap;

  Widget heading(BuildContext context, String title, {VoidCallback? onViewAll});

  /// [description] sits between the heading and the covers.
  Widget seriesRow(
    BuildContext context, {
    required String title,
    required List<ProfileSeriesItem> items,
    required String heroScope,
    Widget? description,
    VoidCallback? onViewAll,
  });

  /// Wraps onto more rows, under a [heading] the block draws.
  Widget seriesGrid(
    BuildContext context, {
    required List<ProfileSeriesItem> items,
    required String heroScope,
  });

  Widget activityRail(
    BuildContext context, {
    required String title,
    required List<ActivityCard> cards,
    VoidCallback? onViewAll,
  });
}

class PhoneProfileBlockRails extends ProfileBlockRails {
  static const double _tileWidth = 112;
  static const double _gridTarget = 108;
  static const double _spacing = 12;
  static const double _actionHeight = 40;

  const PhoneProfileBlockRails();

  @override
  double get gutter => AppConstants.horizontalPadding;

  @override
  double get blockGap => 28;

  @override
  double get columnGap => 0;

  EdgeInsets get _inset => EdgeInsets.symmetric(horizontal: gutter);

  @override
  Widget heading(
    BuildContext context,
    String title, {
    VoidCallback? onViewAll,
  }) => MbSectionHeader(
    title: title,
    onAction: onViewAll,
    // As tall as the action button, so headings side by side line up with or without one.
    trailing: onViewAll == null ? const SizedBox(height: _actionHeight) : null,
    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
  );

  @override
  Widget seriesRow(
    BuildContext context, {
    required String title,
    required List<ProfileSeriesItem> items,
    required String heroScope,
    Widget? description,
    VoidCallback? onViewAll,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(context, title, onViewAll: onViewAll),
        if (description != null)
          Padding(padding: _inset.copyWith(bottom: 12), child: description),
        SizedBox(
          height: ProfileSeriesTile.heightFor(context, _tileWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: _inset,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: _spacing),
            itemBuilder: (context, i) => MbEntrance(
              index: i,
              child: ProfileSeriesTile(
                item: items[i],
                width: _tileWidth,
                heroTag: '${heroScope}_$i',
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget seriesGrid(
    BuildContext context, {
    required List<ProfileSeriesItem> items,
    required String heroScope,
  }) {
    return Padding(
      padding: _inset,
      child: DerivedLayoutBuilder<double>(
        derive: (constraints) => constraints.maxWidth,
        builder: (context, width) {
          final columns = ((width + _spacing) / (_gridTarget + _spacing))
              .floor()
              .clamp(2, 12);
          final tile = (width - (columns - 1) * _spacing) / columns;
          return Wrap(
            spacing: _spacing,
            runSpacing: 16,
            children: [
              for (final (i, item) in items.indexed)
                ProfileSeriesTile(
                  item: item,
                  width: tile,
                  heroTag: '${heroScope}_$i',
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget activityRail(
    BuildContext context, {
    required String title,
    required List<ActivityCard> cards,
    VoidCallback? onViewAll,
  }) => ActivityRail(
    title: title,
    cards: cards,
    onViewAll: onViewAll,
    gutter: gutter,
  );
}
