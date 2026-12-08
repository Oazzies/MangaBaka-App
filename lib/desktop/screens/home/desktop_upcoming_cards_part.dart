part of 'desktop_upcoming_rail.dart';

class _UpcomingWorkCard extends StatelessWidget {
  final SeriesWork work;
  final bool inLibrary;
  final String? coverUrl;
  final SeriesService seriesService;
  final SeriesCoverQueue covers;
  final bool onScreen;

  const _UpcomingWorkCard({
    required this.work,
    required this.inLibrary,
    required this.seriesService,
    required this.covers,
    required this.onScreen,
    this.coverUrl,
  });

  void _openSeries(BuildContext context) async {
    if (work.seriesId == null) return;
    SeriesHoverPreviewController.instance.hide();
    try {
      final series = await seriesService.fetchSeries(work.seriesId.toString());
      if (!context.mounted) return;
      Navigator.of(
        context,
      ).push(AppTransitions.slideRight(SeriesDetailScreen(series: series)));
    } catch (e, st) {
      LoggingService.logger.warning(
        'Opening series ${work.seriesId} failed',
        e,
        st,
      );
      if (context.mounted) {
        AppSnackBar.show(
          context,
          LocalizationService().translate('open_series_failed'),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = work.seriesTitle ?? work.subTitle;
    // The release date is carried by the group header above the card.
    final subtitle = work.sequenceString.isNotEmpty
        ? '${LocalizationService().translate('abbr_volume')} '
              '${work.sequenceString}'
        : '';

    final card = DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: work.seriesId != null ? () => _openSeries(context) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 48,
                height: 68,
                child: DesktopUpcomingCover(
                  url: coverUrl,
                  seriesId: work.seriesId?.toString(),
                  covers: covers,
                  onScreen: onScreen,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.display(
                      color: context.colors.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        color: context.colors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (inLibrary) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        LocalizationService()
                            .translate('upcoming_in_library')
                            .toUpperCase(),
                        style: AppTypography.displayLabel(
                          color: context.colors.accent,
                          fontSize: 9.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (work.seriesId == null) return card;

    final initialSeries = Series(
      id: work.seriesId.toString(),
      state: '',
      title: title,
      nativeTitle: '',
      romanizedTitle: '',
      secondaryTitles: const [],
      coverUrl: coverUrl ?? '',
      rawCoverUrl: coverUrl ?? '',
      authors: const [],
      artists: const [],
      description: '',
      year: '',
      status: '',
      isLicensed: '',
      hasAnime: '',
      contentRating: '',
      type: '',
      rating: '',
      finalVolume: '',
      totalChapters: '',
      links: const [],
      publishers: const [],
      genres: const [],
      tags: const [],
      lastUpdated: '',
    );

    return SeriesHoverPreview(
      series: initialSeries,
      seriesId: work.seriesId.toString(),
      child: card,
    );
  }
}
