import 'package:flutter/widgets.dart';

/// A lazy masonry: item `i` goes to column `i % columns`, and each column is
/// its own [SliverList], so only cards near the viewport are built.
class NewsColumnsSliver extends StatelessWidget {
  final int itemCount;
  final int columns;
  final double gap;
  final Widget Function(BuildContext context, int index) itemBuilder;

  const NewsColumnsSliver({
    super.key,
    required this.itemCount,
    required this.columns,
    required this.gap,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return SliverList.builder(itemCount: itemCount, itemBuilder: itemBuilder);
    }
    return SliverCrossAxisGroup(
      slivers: [
        for (var c = 0; c < columns; c++) ...[
          if (c > 0)
            SliverConstrainedCrossAxis(
              maxExtent: gap,
              sliver: const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),
          SliverCrossAxisExpanded(
            flex: 1,
            sliver: SliverList.builder(
              itemCount: _countFor(c),
              itemBuilder: (context, row) =>
                  itemBuilder(context, row * columns + c),
            ),
          ),
        ],
      ],
    );
  }

  int _countFor(int column) =>
      itemCount <= column ? 0 : (itemCount - column + columns - 1) ~/ columns;
}
