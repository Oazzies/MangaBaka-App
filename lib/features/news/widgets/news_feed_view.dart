import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/widgets/news_card.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/news/widgets/news_day_slivers.dart';
import 'package:mangabaka_app/features/news/widgets/news_feed_footer.dart';
import 'package:mangabaka_app/features/news/widgets/news_series_drawer.dart';
import 'package:mangabaka_app/features/news/widgets/news_skeleton.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The articles per day on a phone, in one or two columns.
class NewsFeedView extends StatelessWidget {
  final NewsFeedController feed;
  final ScrollController scroll;
  final int columns;

  /// Scrolls away with the articles.
  final Widget? header;
  final ValueChanged<News> onOpenArticle;
  final ValueChanged<Series> onOpenSeries;

  const NewsFeedView({
    super.key,
    required this.feed,
    required this.scroll,
    required this.columns,
    required this.onOpenArticle,
    required this.onOpenSeries,
    this.header,
  });

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: scroll,
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      if (header case final header?) SliverToBoxAdapter(child: header),
      if (feed.items.isEmpty && !feed.waiting)
        SliverToBoxAdapter(child: _empty(context))
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.horizontalPadding,
          ),
          sliver: SliverMainAxisGroup(
            slivers: feed.waiting
                ? newsSkeletonSlivers(columns: columns, gap: _gap)
                : newsDaySlivers(
                    days: feed.days,
                    columns: columns,
                    gap: _gap,
                    cardBuilder: (news, index) =>
                        MbEntrance(index: index, child: _card(context, news)),
                  ),
          ),
        ),
      SliverToBoxAdapter(child: NewsFeedFooter(feed: feed)),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
    ],
  );

  Widget _card(BuildContext context, News news) => MbTappable(
    pressedScale: 0.98,
    onTap: () => onOpenArticle(news),
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: NewsCard(
        news: news,
        inLibrary: feed.inLibrary,
        showKind: feed.kind == null,
        coverBuilder: (series, {required alone}) => _cover(series, !alone),
        moreBuilder: (all, hidden) => MbTappable(
          onTap: () => NewsSeriesDrawer.open(
            context,
            series: all,
            library: feed,
            coverBuilder: (_, series) => _cover(series, true),
          ),
          child: NewsMoreTile(count: hidden),
        ),
      ),
    ),
  );

  Widget _cover(Series series, bool named) => NewsCover(
    series: series,
    inLibrary: feed.inLibrary(series.id),
    named: named,
    onTap: () => onOpenSeries(series),
  );

  Widget _empty(BuildContext context) {
    final failed = feed.errorKey != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 96, 32, 24),
      child: Column(
        children: [
          Text(
            newsEmptyMessage(feed),
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: context.colors.textMuted),
          ),
          if (failed || !feed.onlyLibrary) ...[
            const SizedBox(height: 16),
            MbSecondaryButton(
              label: LocalizationService().translate(
                failed ? 'retry' : 'refresh',
              ),
              icon: Icons.refresh_rounded,
              expand: false,
              onPressed: feed.refresh,
            ),
          ],
        ],
      ),
    );
  }
}
