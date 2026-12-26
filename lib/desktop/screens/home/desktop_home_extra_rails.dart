import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/services/publisher_covers.dart';
import 'package:mangabaka_app/features/home/widgets/home_news_card.dart';
import 'package:mangabaka_app/features/home/widgets/publisher_showcase_card.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_card.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';

class DesktopPublishersRail extends StatelessWidget {
  final List<Publisher> publishers;
  final PublisherCovers covers;
  final VoidCallback onViewAll;

  const DesktopPublishersRail({
    super.key,
    required this.publishers,
    required this.covers,
    required this.onViewAll,
  });

  static const double _radius = DesktopTokens.panelRadius;

  @override
  Widget build(BuildContext context) => DesktopCarousel(
    title: LocalizationService().translate('popular_publishers'),
    itemCount: publishers.isEmpty ? 6 : publishers.length,
    itemWidth: PublisherShowcaseCard.width,
    stretch: true,
    itemHeight: (width) => PublisherShowcaseCard.heightOf(context, width),
    onViewAll: onViewAll,
    itemBuilder: (context, i) {
      if (publishers.isEmpty) {
        return const PublisherShowcaseSkeleton(radius: _radius);
      }
      final publisher = publishers[i];
      return DesktopPressable(
        onTap: () => PublisherDetailScreen.open(
          context,
          id: publisher.id,
          publisher: publisher,
        ),
        borderRadius: BorderRadius.circular(_radius),
        builder: (context, hovered, _) => PublisherShowcaseCard(
          publisher: publisher,
          covers: covers,
          upNext: publishers.skip(i + 1).take(2),
          radius: _radius,
          color: hovered
              ? context.colors.surfaceRaised
              : context.colors.surface,
        ),
      );
    },
  );
}

class DesktopNewsRail extends StatelessWidget {
  final List<News> news;
  final VoidCallback onViewAll;

  const DesktopNewsRail({
    super.key,
    required this.news,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) => DesktopCarousel(
    title: LocalizationService().translate('home_latest_news'),
    onViewAll: onViewAll,
    itemCount: news.isEmpty ? 6 : news.length,
    itemWidth: 320,
    stretch: true,
    itemHeight: (_) => HomeNewsCard.heightOf(context),
    itemBuilder: (context, i) => news.isEmpty
        ? const HomeNewsSkeleton()
        : DesktopHoverSurface(
            onTap: () => ExternalLinks.openString(news[i].url),
            idleColor: context.colors.surface,
            borderRadius: BorderRadius.circular(DesktopTokens.panelRadius),
            child: HomeNewsCard(news: news[i], color: Colors.transparent),
          ),
  );
}

class DesktopYourWeekRail extends StatelessWidget {
  final UpcomingData data;
  final List<UpcomingRelease> releases;
  final VoidCallback onOpenCalendar;
  final ValueChanged<UpcomingRelease> onOpenRelease;
  final SeriesPrefetch prefetch;

  const DesktopYourWeekRail({
    super.key,
    required this.data,
    required this.releases,
    required this.onOpenCalendar,
    required this.onOpenRelease,
    required this.prefetch,
  });

  @override
  Widget build(BuildContext context) {
    final textArea = DesktopCoverCard.textAreaHeight(context);
    return DesktopCarousel(
      title: LocalizationService().translate('home_your_week'),
      loading: releases.isEmpty,
      onViewAll: onOpenCalendar,
      itemCount: releases.length,
      coverUrls: [for (final r in releases) data.coverFor(r.work) ?? ''],
      itemWidth: DesktopTokens.railCoverWidth,
      stretch: true,
      itemHeight: (width) => width * 1.5 + textArea,
      itemBuilder: (context, i) => DesktopCoverCard(
        series: data.stubSeries(releases[i].work),
        caption: UpcomingReleaseCard.dayAndVolume(releases[i]),
        onTap: () => onOpenRelease(releases[i]),
        prefetch: prefetch,
        showRating: false,
      ),
    );
  }
}
