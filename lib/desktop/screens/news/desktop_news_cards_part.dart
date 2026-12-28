part of 'desktop_news_screen.dart';

class _NewsCard extends StatelessWidget {
  final News news;
  final NewsFeedController feed;
  final SeriesPrefetch prefetch;

  const _NewsCard({
    required this.news,
    required this.feed,
    required this.prefetch,
  });

  /// What [DesktopCoverCard] keeps free around its cover.
  static const double _hoverBorder = 2;

  @override
  Widget build(BuildContext context) => DesktopHoverSurface(
    onTap: () => ExternalLinks.openString(news.url),
    idleColor: context.colors.surface,
    hoverColor: context.colors.surfaceRaised,
    borderRadius: BorderRadius.circular(DesktopTokens.panelRadius),
    padding: const EdgeInsets.all(14),
    child: NewsCard(
      news: news,
      inLibrary: feed.inLibrary,
      showKind: feed.kind == null,
      coverBuilder: (series, {required alone}) =>
          _cover(series, showTitle: false),
      moreBuilder: (all, hidden) => Padding(
        padding: const EdgeInsets.all(_hoverBorder),
        child: DesktopHoverSurface(
          borderRadius: BorderRadius.circular(10),
          idleColor: context.colors.border,
          hoverColor: context.colors.hoverOf(context.colors.border),
          semanticLabel: NewsSeriesDrawer.titleOf(all),
          onTap: () => NewsSeriesDrawer.open(
            context,
            series: all,
            library: feed,
            coverBuilder: (_, series) => _cover(series, showTitle: true),
          ),
          child: NewsMoreTile(count: hidden),
        ),
      ),
    ),
  );

  Widget _cover(Series series, {required bool showTitle}) => NewsLibraryMark(
    show: feed.inLibrary(series.id),
    inset: 4 + _hoverBorder,
    child: DesktopCoverCard(
      series: series,
      prefetch: prefetch,
      showTitle: showTitle,
      showRating: false,
    ),
  );
}
