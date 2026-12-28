import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/widgets/home_news_card.dart';
import 'package:mangabaka_app/features/news/widgets/news_columns_sliver.dart';
import 'package:mangabaka_app/features/news/widgets/news_days_sliver.dart';

class NewsSkeletonSliver extends StatelessWidget {
  final int columns;
  final double gap;

  const NewsSkeletonSliver({
    super.key,
    required this.columns,
    required this.gap,
  });

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: NewsDayHeading.padding,
          child: Builder(
            builder: (context) => MbSkeleton.line(
              context,
              fontSize: NewsDayHeading.fontSize,
              widthFactor: 0.4,
            ),
          ),
        ),
      ),
      NewsColumnsSliver(
        itemCount: 7 * columns,
        columns: columns,
        gap: gap,
        itemBuilder: (context, _) => Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: SizedBox(
            height: HomeNewsCard.heightOf(context),
            child: const HomeNewsSkeleton(),
          ),
        ),
      ),
    ],
  );
}
