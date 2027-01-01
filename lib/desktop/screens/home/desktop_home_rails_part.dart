part of 'desktop_home_screen.dart';

extension _DesktopHomeRails on DesktopHomeScreenState {
  /// Always wrapped, docked or not, so the feed never changes tree position.
  Widget _withUpcomingOverlay(Widget feed, {required bool docked}) =>
      DesktopUpcomingOverlay(
        feed: feed,
        railWidth: DesktopHomeScreenState._railWidth,
        open: !docked && _upcomingOpen,
        built: !docked && _upcomingBuilt,
        rail: _upcomingRail(topPadding: 16),
      );

  Widget _upcomingRail({double topPadding = 56}) => DesktopUpcomingRail(
    data: _feed.upcoming,
    loading:
        _feed.isWaiting(HomeSection.upcoming) ||
        (_feed.loadingRails && _feed.hasFailed(HomeSection.upcoming)),
    loadingMore: _feed.loadingMoreUpcoming,
    loadMoreFailed: _feed.upcomingLoadMoreFailed,
    onLoadMore: _feed.loadMoreUpcoming,
    onRetry: _feed.hasFailed(HomeSection.upcoming) ? _feed.retryFailed : null,
    view: _upcomingView,
    topPadding: topPadding,
    onOpenCalendar: _go.calendar,
    onOpenRelease: (r) => openUpcomingSeries(context, _feed.upcoming, r.work),
  );

  Widget _padded(Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DesktopTokens.pagePadding,
      0,
      DesktopTokens.pagePadding,
      DesktopTokens.sectionGap,
    ),
    child: child,
  );

  List<Widget> _section(HomeSection section) {
    final l10n = LocalizationService();
    final feed = _feed;
    final waiting = feed.isWaiting(section);

    Widget rail(
      List<Series> series, {
      String? title,
      bool? loading,
      VoidCallback? onViewAll,
    }) => DesktopHomeRail(
      title: title ?? l10n.translate(section.labelKey),
      series: series,
      loading: loading ?? waiting,
      onViewAll: onViewAll,
      prefetch: getIt<SeriesService>().prefetchSeries,
    );
    Widget untitled() => DesktopHomeRail(
      title: null,
      series: const [],
      loading: true,
      prefetch: getIt<SeriesService>().prefetchSeries,
    );

    return switch (section) {
      HomeSection.trending => [
        _padded(
          DesktopTrendingBoard(
            series: feed.trending,
            loading: feed.loadingTrending,
            selectedType: feed.trendingType,
            window: feed.trendingWindowDays,
            onTypeChanged: feed.setTrendingType,
            onWindowChanged: feed.setTrendingWindow,
            onViewAll: _go.trending,
            onRetry: feed.hasFailed(section) ? feed.retryFailed : null,
            metadata: getIt<MetadataService>(),
          ),
        ),
      ],
      // Stands beside the feed, not in it.
      HomeSection.upcoming => const [],
      HomeSection.yourWeek => [
        if (waiting || feed.yourWeek.isNotEmpty)
          _padded(
            DesktopYourWeekRail(
              data: feed.upcoming,
              releases: feed.yourWeek,
              onOpenCalendar: () => _go.calendar(onlyLibrary: true),
              onOpenRelease: (r) =>
                  openUpcomingSeries(context, feed.upcoming, r.work),
              prefetch: getIt<SeriesService>().prefetchSeries,
            ),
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
          untitled(),
      ],
      HomeSection.topGenres => [
        for (var i = 0; i < feed.pendingGenreRails; i++) untitled(),
        for (final top in feed.genreRails)
          rail(
            top.series,
            title: HomeNavigation.genreTitle(top.genre),
            onViewAll: () => _go.genre(top.genre),
          ),
      ],
      HomeSection.publishers => [
        if (waiting || feed.publishers.isNotEmpty)
          _padded(
            DesktopPublishersRail(
              publishers: feed.publishers,
              covers: feed.publisherCovers,
              onViewAll: _go.publishers,
            ),
          ),
      ],
      HomeSection.stacks => [
        if (waiting || feed.stacks.isNotEmpty)
          _padded(
            HomeStacksRail(
              stacks: feed.stacks,
              featured: feed.stacksFeatured,
              loading: waiting,
            ),
          ),
      ],
      HomeSection.followedStacks => [
        if (waiting || feed.followedStacks.isNotEmpty)
          _padded(
            StacksRail(
              title: l10n.translate(section.labelKey),
              stacks: feed.followedStacks,
              loading: waiting,
              onViewAll: _go.followedStacks,
            ),
          ),
      ],
      HomeSection.news => [
        if (waiting || feed.news.isNotEmpty)
          _padded(DesktopNewsRail(news: feed.news, onViewAll: _go.news)),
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
