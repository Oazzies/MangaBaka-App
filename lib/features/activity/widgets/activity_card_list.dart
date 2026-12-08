import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_tile.dart';

const double _spacing = 12;

/// Cards in one column, or two when there is room. For a scrolling feed use [SliverActivityCards].
class ActivityCardList extends StatelessWidget {
  final List<ActivityCard> cards;

  const ActivityCardList({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    return DerivedLayoutBuilder<int>(
      derive: (constraints) =>
          (constraints.maxWidth / ActivityCardTile.maxWidth).ceil().clamp(1, 2),
      builder: (context, columns) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var row = 0; row * columns < cards.length; row++) ...[
            if (row > 0) const SizedBox(height: _spacing),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < columns; col++) ...[
                  if (col > 0) const SizedBox(width: _spacing),
                  Expanded(
                    child: row * columns + col < cards.length
                        ? ActivityCardTile(card: cards[row * columns + col])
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
}

SliverGridDelegate _grid(BuildContext context) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: ActivityCardTile.maxWidth,
      mainAxisExtent: ActivityCardTile.heightFor(context),
      mainAxisSpacing: _spacing,
      crossAxisSpacing: _spacing,
    );

/// Placeholders for a first page; never shown over cards already on screen.
class SliverActivitySkeletons extends StatelessWidget {
  final int count;

  const SliverActivitySkeletons({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return SliverGrid(
      gridDelegate: _grid(context),
      delegate: SliverChildBuilderDelegate(
        (context, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          ),
        ),
        childCount: count,
      ),
    );
  }
}

class SliverActivityCards extends StatelessWidget {
  final List<ActivityCard> cards;

  const SliverActivityCards({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    return SliverGrid(
      gridDelegate: _grid(context),
      delegate: SliverChildBuilderDelegate(
        (context, i) => MbEntrance(
          key: ValueKey(cards[i].id),
          index: i,
          child: ActivityCardTile(card: cards[i]),
        ),
        childCount: cards.length,
        findChildIndexCallback: (key) {
          final id = (key as ValueKey<String>).value;
          final i = cards.indexWhere((c) => c.id == id);
          return i < 0 ? null : i;
        },
      ),
    );
  }
}
