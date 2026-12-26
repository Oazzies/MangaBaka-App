part of 'desktop_upcoming_rail.dart';

class _UpcomingReleaseCard extends StatelessWidget {
  final UpcomingData data;
  final UpcomingRelease release;
  final VoidCallback onOpen;

  const _UpcomingReleaseCard({
    required this.data,
    required this.release,
    required this.onOpen,
  });

  void _open() {
    SeriesHoverPreviewController.instance.hide();
    onOpen();
  }

  @override
  Widget build(BuildContext context) {
    final work = release.work;
    final title = data.titleOf(work);
    // The release date is carried by the group header above the card.
    final subtitle = [
      if (work.sequenceString.isNotEmpty)
        '${LocalizationService().translate('abbr_volume')} '
            '${work.sequenceString}',
      for (final format in release.formats) SeriesLabels.medium(format),
    ].join(' · ');

    final card = DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: work.seriesId != null ? _open : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UpcomingCover(
              data: data,
              work: work,
              width: 48,
              radius: 8,
              markLibrary: false,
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
                  if (data.isInLibrary(work)) ...[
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

    return SeriesHoverPreview(
      series: data.stubSeries(work),
      seriesId: work.seriesId.toString(),
      child: card,
    );
  }
}

class _UpcomingSkeleton extends StatelessWidget {
  const _UpcomingSkeleton();

  @override
  Widget build(BuildContext context) => ListView.builder(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    itemCount: 13,
    itemBuilder: (context, i) => i == 0
        ? Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 4, 12),
            child: MbSkeleton.line(
              context,
              fontSize: 22,
              widthFactor: 0.5,
              lineHeight: 1,
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DesktopCard(
              showBorder: false,
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MbSkeleton(width: 48, height: 72, radius: 8),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MbSkeleton.line(
                          context,
                          fontSize: 13.5,
                          widthFactor: 0.8,
                        ),
                        const SizedBox(height: 4),
                        MbSkeleton.line(
                          context,
                          fontSize: 12,
                          widthFactor: 0.45,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}
