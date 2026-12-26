import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/home/widgets/home_news_card.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

/// The newest articles, each with the cover of the series it is about.
class HomeNewsRail extends StatelessWidget {
  final List<News> news;
  final bool loading;
  final VoidCallback onViewAll;

  const HomeNewsRail({
    super.key,
    required this.news,
    required this.loading,
    required this.onViewAll,
  });

  static const double _width = 292;

  @override
  Widget build(BuildContext context) {
    if (!loading && news.isEmpty) return const SizedBox.shrink();
    final skeleton = news.isEmpty;
    return HomeRailFrame(
      title: LocalizationService().translate('home_latest_news'),
      onViewAll: onViewAll,
      height: HomeNewsCard.heightOf(context),
      itemWidth: _width,
      skeleton: skeleton,
      itemCount: skeleton ? 3 : news.length,
      itemBuilder: (context, i) => SizedBox(
        width: _width,
        child: skeleton
            ? const HomeNewsSkeleton()
            : MbEntrance(
                index: i,
                child: MbTappable(
                  pressedScale: 0.97,
                  onTap: () => ExternalLinks.openString(news[i].url),
                  child: HomeNewsCard(
                    news: news[i],
                    color: context.colors.surface,
                  ),
                ),
              ),
      ),
    );
  }
}
