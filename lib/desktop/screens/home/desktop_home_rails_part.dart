part of 'desktop_home_screen.dart';

extension _DesktopHomeRails on DesktopHomeScreenState {
  /// Always wrapped, docked or not, so the feed never changes tree position.
  Widget _withUpcomingOverlay(Widget feed, {required bool showRail}) =>
      DesktopUpcomingOverlay(
        feed: feed,
        railWidth: DesktopHomeScreenState._railWidth,
        open: !showRail && _upcomingOpen,
        built: !showRail && _upcomingBuilt,
        rail: _upcomingRail(
          topPadding: 16,
          onScreen: !showRail && _upcomingOpen,
        ),
      );

  Widget _upcomingRail({double topPadding = 56, bool onScreen = true}) =>
      DesktopUpcomingRail(
        seriesService: getIt<SeriesService>(),
        covers: _upcomingCovers,
        data: _feed.upcoming,
        loading: _feed.loadingRails,
        loadingMore: _feed.loadingMoreUpcoming,
        loadMoreFailed: _feed.upcomingLoadMoreFailed,
        onLoadMore: _feed.loadMoreUpcoming,
        view: _upcomingView,
        topPadding: topPadding,
        onScreen: onScreen,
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

  Widget _publishersRail() =>
      HomePublishersRail(publishers: _feed.publishers, horizontalPadding: 0);

  Widget _stacksRail() => HomeStacksRail(
    service: getIt<StackService>(),
    status: getIt<StackStatusController>(),
  );

  Widget _rail(
    String title,
    List<Series> series, {
    bool? loading,
    VoidCallback? onViewAll,
  }) => DesktopHomeRail(
    title: title,
    series: series,
    loading: loading ?? _feed.loadingRails,
    onViewAll: onViewAll,
    prefetch: getIt<SeriesService>().prefetchSeries,
  );
}
