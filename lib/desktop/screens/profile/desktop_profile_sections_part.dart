part of 'desktop_profile_screen.dart';

extension _DesktopProfileSections on DesktopProfileScreenState {
  Widget _mainColumn(LocalizationService l10n, {required bool inline}) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        DesktopTokens.pagePadding,
        0,
        // Beside the overview sidebar, the gutter between the two is the sidebar's.
        inline ? DesktopTokens.pagePadding : DesktopTokens.pagePadding * 0.75,
        48,
      ),
      children: [
        _IdentityCard(this),
        const SizedBox(height: 16),
        myStacks,
        DesktopRecentActivity(controller: recentActivity),
        if (inline) ...[
          const SizedBox(height: DesktopTokens.sectionGap),
          _overview(l10n, twoColumns: true),
        ],
        const SizedBox(height: DesktopTokens.sectionGap),
        DesktopProfileCharts(
          key: const ValueKey('charts'),
          history: readingHistory,
          scores: statisticsSettled ? statistics.scoreSpread : null,
        ),
        if (inline)
          for (final card in _countCards(l10n)) ...[
            const SizedBox(height: DesktopTokens.sectionGap),
            card,
          ],
        if (statistics.highestRated != null ||
            statistics.mostReread != null) ...[
          const SizedBox(height: DesktopTokens.sectionGap),
          DesktopSectionTitle(title: l10n.translate('standout_picks')),
          _standouts(l10n),
        ],
        const SizedBox(height: DesktopTokens.sectionGap),
        // Keyed: the inline overview shifts the rows below it, and keys keep their state.
        _activity(
          const ValueKey('recently_changed'),
          l10n.translate('recently_changed'),
          recentlyChanged,
          onNearEnd: fetchRecentlyChanged,
          loading: isLoadingChanged && recentlyChanged.isEmpty,
        ),
        const SizedBox(height: DesktopTokens.sectionGap),
        _activity(
          const ValueKey('recently_added'),
          l10n.translate('recently_added'),
          recentlyAdded,
          onNearEnd: fetchRecentlyAdded,
          loading: isLoadingAdded && recentlyAdded.isEmpty,
        ),
      ],
    );
  }

  Widget _overview(LocalizationService l10n, {bool twoColumns = false}) {
    final rows = [
      (
        Icons.book_rounded,
        l10n.translate('total_series'),
        NumberUtils.formatCount(totals.totalSeries),
      ),
      (
        Icons.article_rounded,
        l10n.translate('chapters_read'),
        NumberUtils.formatCount(totals.chaptersRead),
      ),
      (
        Icons.library_books_rounded,
        l10n.translate('volumes_read'),
        NumberUtils.formatCount(totals.volumesRead),
      ),
      (
        Icons.star_rounded,
        l10n.translate('mean_score'),
        totals.meanScore.toStringAsFixed(1),
      ),
      (
        Icons.check_circle_rounded,
        l10n.translate('completion'),
        '${totals.completionRate.toStringAsFixed(1)}%',
      ),
      (
        Icons.flag_rounded,
        l10n.translate('finish_rate'),
        '${totals.finishRate.toStringAsFixed(1)}%',
      ),
      (
        Icons.replay_rounded,
        l10n.translate('total_rereads'),
        NumberUtils.formatCount(totals.totalRereads),
      ),
    ];

    Widget column(List<(IconData, String, String)> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Divider(height: 1, color: context.colors.border),
          _OverviewRow(
            icon: items[i].$1,
            label: items[i].$2,
            value: items[i].$3,
          ),
        ],
      ],
    );

    final split = (rows.length + 1) ~/ 2;

    return DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopSectionTitle(
            title: l10n.translate('reading_stats'),
            padding: const EdgeInsets.only(bottom: 6),
          ),
          if (twoColumns)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: column(rows.sublist(0, split))),
                const SizedBox(width: 40),
                Expanded(child: column(rows.sublist(split))),
              ],
            )
          else
            column(rows),
        ],
      ),
    );
  }

  List<Widget> _countCards(LocalizationService l10n) => [
    if (statistics.topGenres.isNotEmpty)
      DesktopCountsCard(
        title: l10n.translate('genres'),
        counts: statistics.topGenres,
        nameOf: getIt<MetadataService>().getGenreLabel,
        onTap: (genre) => BrowseNavigation.searchByGenre(context, genre),
      ),
    if (statistics.topPublishers.isNotEmpty)
      DesktopCountsCard(
        title: l10n.translate('library_your_publishers'),
        counts: statistics.topPublishers,
        onTap: (name) => openPublisherByName(context, name),
      ),
  ];

  Widget _standouts(LocalizationService l10n) {
    final cards = <Widget>[
      if (statistics.highestRated != null)
        _StandoutCard(
          entry: statistics.highestRated!,
          label: l10n.translate('highest_rated'),
          icon: Icons.star_rounded,
          value:
              '${l10n.translate('score')}: ${statistics.highestRated!.libraryEntry.rating ?? 0}',
        ),
      if (statistics.mostReread != null)
        _StandoutCard(
          entry: statistics.mostReread!,
          label: l10n.translate('most_reread'),
          icon: Icons.replay_rounded,
          value:
              '${statistics.mostReread!.libraryEntry.numberOfRereads} ${l10n.translate('rereads')}',
        ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: cards[i]),
        ],
        if (cards.length == 1) const Spacer(),
      ],
    );
  }

  Widget _activity(
    Key key,
    String title,
    List<LibraryEntry> entries, {
    required VoidCallback onNearEnd,
    required bool loading,
  }) {
    if (!loading && entries.isEmpty) return SizedBox.shrink(key: key);
    final textArea = DesktopCoverCard.textAreaHeight(context);
    return DesktopCarousel(
      key: key,
      title: title,
      loading: loading,
      itemCount: entries.length,
      itemWidth: 130,
      stretch: true,
      itemHeight: (width) => width * 1.5 + textArea,
      onNearEnd: onNearEnd,
      itemBuilder: (context, i) => DesktopCoverCard(
        series: entries[i].series,
        prefetch: getIt<SeriesService>().prefetchSeries,
        caption: LocalizationService().translate(entries[i].state),
      ),
    );
  }
}
