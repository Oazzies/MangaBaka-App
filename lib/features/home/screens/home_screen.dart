import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/network/retry_on_recovery.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/screens/home_navigation.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/home/services/home_extras_service.dart';
import 'package:mangabaka_app/features/home/widgets/home_app_bar.dart';
import 'package:mangabaka_app/features/home/widgets/home_empty_state.dart';
import 'package:mangabaka_app/features/home/widgets/home_news_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_publishers_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_trending_section.dart';
import 'package:mangabaka_app/features/home/widgets/home_upcoming_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_your_week_rail.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/home_stacks_rail.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';

/// Mirrors the sections of the web `/discover` page, and adds the user's own.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static final _logger = LoggingService.logger;

  late final HomeFeedController _feed;
  late final HomeNavigation _go = HomeNavigation(context, _feed);

  @override
  void initState() {
    super.initState();
    final auth = getIt<ProfileAuthService>();
    final library = getIt<LibraryService>();
    _feed = HomeFeedController(
      auth: auth,
      library: library,
      onStacksShown: getIt<StackStatusController>().request,
      extras: HomeExtrasService(
        auth: auth,
        library: library,
        series: getIt<SeriesService>(),
        news: getIt<NewsService>(),
        stacks: getIt<StackService>(),
        publishers: getIt<PublisherSearchService>(),
      ),
    )..start();
    _logger.info('HomeScreen initialized');
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RetryOnRecovery(
      status: getIt<BackendHealthService>().status,
      retry: _feed.retryFailed,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          LocalizationService(),
          SettingsManager(),
          _feed,
        ]),
        builder: (context, _) {
          final visible = HomeLayout.stored().visible;
          return Scaffold(
            backgroundColor: context.colors.background,
            appBar: HomeAppBar(onCustomize: _go.customize),
            body: MbRefreshIndicator(
              color: context.colors.accent,
              backgroundColor: context.colors.surface,
              onRefresh: _feed.refresh,
              child: WidgetUtils.responsiveConstraint(
                ListView(
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  // The next sections are built, and load their covers, before they are reached.
                  scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                  children: [
                    if (!visible.any(_feed.isAvailable))
                      HomeEmptyState(onCustomize: _go.customize),
                    for (final section in visible) ..._section(section),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _section(HomeSection section) {
    final l10n = LocalizationService();
    final feed = _feed;
    final waiting = feed.isWaiting(section);

    HomeRail rail(
      List<Series> series, {
      String? title,
      bool? loading,
      VoidCallback? onViewAll,
    }) => HomeRail(
      title: title ?? l10n.translate(section.labelKey),
      series: series,
      loading: loading ?? waiting,
      onViewAll: onViewAll,
    );

    return switch (section) {
      HomeSection.trending => [
        HomeTrendingSection(
          series: feed.trending,
          loading: feed.loadingTrending,
          selectedType: feed.trendingType,
          window: feed.trendingWindowDays,
          onTypeChanged: feed.setTrendingType,
          onWindowChanged: feed.setTrendingWindow,
          onViewAll: _go.trending,
          onRetry: feed.hasFailed(section) ? feed.retryFailed : null,
        ),
      ],
      HomeSection.upcoming => [
        HomeUpcomingRail(
          data: feed.upcoming,
          loading: waiting,
          onOpenCalendar: _go.calendar,
          onOpenRelease: (r) =>
              openUpcomingSeries(context, feed.upcoming, r.work),
        ),
      ],
      HomeSection.yourWeek => [
        HomeYourWeekRail(
          data: feed.upcoming,
          releases: feed.yourWeek,
          loading: waiting,
          onOpenCalendar: () => _go.calendar(onlyLibrary: true),
          onOpenRelease: (r) =>
              openUpcomingSeries(context, feed.upcoming, r.work),
        ),
      ],
      HomeSection.forYou => [rail(feed.forYou, onViewAll: _go.forYou)],
      HomeSection.becauseYouRead => [
        if (feed.because.series.isNotEmpty)
          rail(
            feed.because.series,
            title: _go.becauseTitle,
            onViewAll: _go.because,
          )
        else if (waiting)
          const HomeRail(title: null, series: [], loading: true),
      ],
      HomeSection.topGenres => [
        for (var i = 0; i < feed.pendingGenreRails; i++)
          const HomeRail(title: null, series: [], loading: true),
        for (final top in feed.genreRails)
          rail(
            top.series,
            title: HomeNavigation.genreTitle(top.genre),
            onViewAll: () => _go.genre(top.genre),
          ),
      ],
      HomeSection.publishers => [
        HomePublishersRail(
          publishers: feed.publishers,
          covers: feed.publisherCovers,
          loading: waiting,
          onViewAll: _go.publishers,
        ),
      ],
      HomeSection.stacks => [
        HomeStacksRail(
          stacks: feed.stacks,
          featured: feed.stacksFeatured,
          loading: waiting,
        ),
      ],
      HomeSection.followedStacks => [
        StacksRail(
          title: l10n.translate(section.labelKey),
          stacks: feed.followedStacks,
          loading: waiting,
          onViewAll: _go.followedStacks,
        ),
      ],
      HomeSection.news => [
        HomeNewsRail(news: feed.news, loading: waiting, onViewAll: _go.news),
      ],
      HomeSection.rising => [rail(feed.rising, loading: feed.loadingRails)],
      HomeSection.hiddenGems => [
        rail(feed.hiddenGems, loading: feed.loadingRails),
      ],
      HomeSection.newReleases => [
        rail(
          feed.newReleases,
          loading: feed.loadingRails,
          onViewAll: _go.newReleases,
        ),
      ],
    };
  }
}
