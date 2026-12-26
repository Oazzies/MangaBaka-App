import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/widgets/cover_preloader.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_card.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_cover_fan.dart';

/// Row height is derived at layout time, so a window resize never rebuilds the grid.
class StackGridDelegate extends SliverGridDelegate {
  final double maxTileWidth;
  final double spacing;
  final double runSpacing;

  final double textHeight;

  const StackGridDelegate({
    required this.textHeight,
    this.maxTileWidth = 200,
    this.spacing = 14,
    this.runSpacing = 22,
  });

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final extent = constraints.crossAxisExtent;
    final columns = math.max(
      1,
      ((extent + spacing) / (maxTileWidth + spacing)).ceil(),
    );
    final tileWidth = (extent - spacing * (columns - 1)) / columns;
    final tileHeight = StackCoverFan.heightFor(tileWidth) + textHeight;
    return SliverGridRegularTileLayout(
      crossAxisCount: columns,
      mainAxisStride: tileHeight + runSpacing,
      crossAxisStride: tileWidth + spacing,
      childMainAxisExtent: tileHeight,
      childCrossAxisExtent: tileWidth,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(StackGridDelegate oldDelegate) =>
      oldDelegate.maxTileWidth != maxTileWidth ||
      oldDelegate.spacing != spacing ||
      oldDelegate.runSpacing != runSpacing ||
      oldDelegate.textHeight != textHeight;
}

class SliverStackGrid extends StatelessWidget {
  final List<StackSummary> stacks;
  final bool loading;
  final bool showVisibility;

  const SliverStackGrid({
    super.key,
    required this.stacks,
    this.loading = false,
    this.showVisibility = false,
  });

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    final skeleton = loading && stacks.isEmpty;
    return SliverGrid(
      gridDelegate: StackGridDelegate(
        textHeight: StackCard.textHeight(context),
        maxTileWidth: desktop ? 230 : 190,
        spacing: desktop ? 18 : 14,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, i) => skeleton
            ? const StackCardSkeleton()
            : MbEntrance(
                index: i,
                child: StackCard(
                  stack: stacks[i],
                  showVisibility: showVisibility,
                ),
              ),
        childCount: skeleton ? 6 : stacks.length,
      ),
    );
  }
}

class StacksRail extends StatelessWidget {
  final String title;
  final List<StackSummary> stacks;
  final bool loading;
  final VoidCallback? onViewAll;
  final bool showVisibility;
  final Widget? trailing;

  final double phoneCardWidth;

  final double gutter;

  const StacksRail({
    super.key,
    required this.title,
    required this.stacks,
    this.loading = false,
    this.onViewAll,
    this.showVisibility = false,
    this.trailing,
    this.phoneCardWidth = 168,
    this.gutter = AppConstants.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    if (!loading && stacks.isEmpty) return const SizedBox.shrink();
    final skeleton = loading && stacks.isEmpty;
    final count = skeleton ? 5 : stacks.length;
    Widget item(BuildContext context, int i) => skeleton
        ? const StackCardSkeleton()
        : StackCard(stack: stacks[i], showVisibility: showVisibility);

    if (DesktopLayout.isActive(context)) {
      return DesktopCarousel(
        title: title,
        itemCount: count,
        itemWidth: 220,
        itemHeight: (w) => StackCard.heightFor(context, w),
        onViewAll: onViewAll,
        trailing: trailing,
        itemBuilder: item,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MbSectionHeader(
          title: title,
          onAction: onViewAll,
          trailing: trailing,
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
        ),
        SizedBox(
          height: StackCard.heightFor(context, phoneCardWidth),
          child: CoverPreloader(
            urls: [
              for (final s in stacks)
                for (var i = 0; i < StackCoverFan.slots; i++)
                  i < s.covers.length ? s.covers[i].url : '',
            ],
            itemExtent: phoneCardWidth + 14,
            perStep: StackCoverFan.slots,
            coverWidth: StackCoverFan.coverWidthFor(phoneCardWidth),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              physics: skeleton ? const NeverScrollableScrollPhysics() : null,
              padding: EdgeInsets.symmetric(horizontal: gutter),
              itemCount: count,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, i) => SizedBox(
                width: phoneCardWidth,
                child: skeleton
                    ? item(context, i)
                    : MbEntrance(index: i, child: item(context, i)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class StackCardSkeleton extends StatelessWidget {
  const StackCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      widthFactor: widthFactor,
      child: MbSkeleton(height: height),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StackCoverFan(covers: [], loading: true),
        const SizedBox(height: 12),
        bar(0.85, 13),
        const SizedBox(height: 8),
        bar(0.55, 10),
      ],
    );
  }
}
