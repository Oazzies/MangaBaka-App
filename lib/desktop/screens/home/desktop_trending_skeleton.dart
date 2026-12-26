import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_featured_layout.dart';

/// The trending board before its first answer, with every part where the board puts it.
class DesktopTrendingSkeleton extends StatelessWidget {
  final bool stacked;
  final int columns;
  final int rankedCount;

  /// Of the featured card, which side by side is the whole board's.
  final double height;

  const DesktopTrendingSkeleton({
    super.key,
    required this.stacked,
    required this.columns,
    required this.rankedCount,
    required this.height,
  });

  static const double rankedCoverWidth = 46;

  @override
  Widget build(BuildContext context) {
    if (stacked) {
      final rows = [
        for (var i = 0; i < rankedCount ~/ columns; i++)
          const _RankedRowSkeleton(),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: height, child: const _FeaturedSkeleton()),
          const SizedBox(height: 16),
          if (columns == 1)
            Column(children: rows)
          else
            Row(
              children: [
                Expanded(child: Column(children: rows)),
                const SizedBox(width: 12),
                Expanded(child: Column(children: rows)),
              ],
            ),
        ],
      );
    }

    final column = Column(
      children: [
        for (var i = 0; i < rankedCount ~/ 2; i++)
          const Expanded(child: _RankedRowSkeleton()),
      ],
    );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(flex: 5, child: _FeaturedSkeleton()),
          const SizedBox(width: 20),
          Expanded(
            flex: 6,
            child: Row(
              children: [
                Expanded(child: column),
                const SizedBox(width: 12),
                Expanded(child: column),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RankedRowSkeleton extends StatelessWidget {
  const _RankedRowSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(
          children: [
            const SizedBox(width: 34),
            const MbSkeleton(
              width: DesktopTrendingSkeleton.rankedCoverWidth,
              height: DesktopTrendingSkeleton.rankedCoverWidth * 1.5,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MbSkeleton.line(context, fontSize: 14, widthFactor: 0.8),
                  const SizedBox(height: 3),
                  MbSkeleton.line(context, fontSize: 12, widthFactor: 0.4),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FeaturedSkeleton extends StatelessWidget {
  const _FeaturedSkeleton();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(DesktopTokens.panelRadius),
    ),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: DesktopFeaturedLayout(
        cover: const AspectRatio(
          aspectRatio: 2 / 3,
          child: MbSkeleton(radius: 12),
        ),
        info: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MbSkeleton(width: 110, height: 24, radius: 12),
            const SizedBox(height: 16),
            MbSkeleton.line(context, fontSize: 28, widthFactor: 0.9),
            MbSkeleton.line(context, fontSize: 28, widthFactor: 0.6),
            const SizedBox(height: 10),
            MbSkeleton.line(context, fontSize: 13.5, widthFactor: 0.45),
          ],
        ),
      ),
    ),
  );
}
