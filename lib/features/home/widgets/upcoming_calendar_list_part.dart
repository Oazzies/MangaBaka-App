part of 'upcoming_calendar.dart';

typedef _Row = ({UpcomingDay? header, List<UpcomingRelease> releases});

/// Fixed heights, so the offset of a day is arithmetic and not a guess.
class _Layout {
  final List<UpcomingDay> days;
  final List<_Row> rows;
  final List<double> dayOffsets;
  final int columns;
  final double headerExtent;
  final double rowExtent;

  static const double gap = 8;

  const _Layout.empty()
    : days = const [],
      rows = const [],
      dayOffsets = const [],
      columns = 1,
      headerExtent = 0,
      rowExtent = 0;

  const _Layout._({
    required this.days,
    required this.rows,
    required this.dayOffsets,
    required this.columns,
    required this.headerExtent,
    required this.rowExtent,
  });

  factory _Layout.of(
    BuildContext context,
    List<UpcomingDay> days,
    int columns,
  ) {
    final header = _DayHeader.heightOf(context);
    final row = UpcomingReleaseRow.heightOf(context) + gap;
    final rows = <_Row>[];
    final offsets = <double>[];
    var offset = 0.0;
    for (final day in days) {
      offsets.add(offset);
      rows.add((header: day, releases: const []));
      offset += header;
      for (var i = 0; i < day.releases.length; i += columns) {
        rows.add((
          header: null,
          releases: day.releases.skip(i).take(columns).toList(),
        ));
        offset += row;
      }
    }
    return _Layout._(
      days: days,
      rows: rows,
      dayOffsets: offsets,
      columns: columns,
      headerExtent: header,
      rowExtent: row,
    );
  }

  double extentOf(int index) =>
      rows[index].header == null ? rowExtent : headerExtent;

  int dayAt(double offset) {
    // A finger-width past the heading still counts as the day before.
    final at = offset + 1;
    var day = 0;
    while (day + 1 < dayOffsets.length && dayOffsets[day + 1] <= at) {
      day++;
    }
    return day;
  }
}

class _CalendarList extends StatelessWidget {
  final UpcomingController controller;
  final ScrollController scroll;
  final _Layout layout;
  final ValueChanged<UpcomingRelease> onOpenRelease;
  final ValueChanged<SeriesWork> onOpenWork;

  const _CalendarList({
    required this.controller,
    required this.scroll,
    required this.layout,
    required this.onOpenRelease,
    required this.onOpenWork,
  });

  @override
  Widget build(BuildContext context) {
    final empty = layout.rows.isEmpty;
    return CustomScrollView(
      controller: scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
      slivers: [
        if (empty && !controller.loading)
          SliverToBoxAdapter(child: _empty(context)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.horizontalPadding,
          ),
          sliver: SliverVariedExtentList.builder(
            itemCount: layout.rows.length,
            itemExtentBuilder: (index, _) =>
                index < layout.rows.length ? layout.extentOf(index) : null,
            itemBuilder: _row,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppConstants.horizontalPadding,
              8,
              AppConstants.horizontalPadding,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: _footer(),
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, int index) {
    final row = layout.rows[index];
    final header = row.header;
    if (header != null) return _DayHeader(day: header);
    return Padding(
      padding: const EdgeInsets.only(bottom: _Layout.gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < layout.columns; i++) ...[
            if (i > 0) const SizedBox(width: _Layout.gap),
            Expanded(
              child: i < row.releases.length
                  ? UpcomingReleaseRow(
                      data: controller.data,
                      release: row.releases[i],
                      onOpenSeries: () => onOpenRelease(row.releases[i]),
                      onOpenWork: onOpenWork,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _footer() {
    if (LoadMoreFooter.isShown(
      loading: controller.loading,
      failed: controller.loadMoreFailed,
    )) {
      return LoadMoreFooter(
        loading: controller.loading,
        failed: controller.loadMoreFailed,
        onRetry: controller.retry,
      );
    }
    if (!controller.hasLater) return const SizedBox.shrink();
    return Center(
      child: MbPill(
        label: LocalizationService().translate('upcoming_load_more'),
        icon: Icons.expand_more_rounded,
        onTap: controller.showLater,
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = LocalizationService();
    final narrowed = controller.query.isNotEmpty || !controller.filter.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 96, 32, 24),
      child: Column(
        children: [
          Text(
            l10n.translate(
              controller.errorKey ??
                  (controller.onlyLibrary && !narrowed
                      ? 'no_upcoming_in_library'
                      : 'no_results'),
            ),
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: context.colors.textMuted),
          ),
          if (controller.errorKey != null) ...[
            const SizedBox(height: 16),
            MbSecondaryButton(
              label: l10n.translate('retry'),
              icon: Icons.refresh_rounded,
              expand: false,
              onPressed: controller.retry,
            ),
          ],
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  final UpcomingDay day;

  const _DayHeader({required this.day});

  static const double _size = 19;

  static double heightOf(BuildContext context) =>
      (MediaQuery.textScalerOf(context).scale(_size) * 1.3 + 26).ceilToDouble();

  static String _count(int n) => LocalizationService()
      .translate(n == 1 ? 'upcoming_count_one' : 'upcoming_count')
      .replaceAll('{count}', '$n');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final date = day.day;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      child: Row(
        children: [
          Text(
            date == null
                ? LocalizationService()
                      .translate('upcoming_date_tba')
                      .toUpperCase()
                : UpcomingDayLabel.date(date).toUpperCase(),
            maxLines: 1,
            style: AppTypography.display(
              color: date != null && UpcomingDayLabel.isToday(date)
                  ? c.accent
                  : c.text,
              fontSize: date == null ? 14 : _size,
              height: 1.2,
            ),
          ),
          if (date != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                UpcomingDayLabel.relative(date).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.displayLabel(
                  color: c.textMuted,
                  fontSize: 11,
                ),
              ),
            ),
          ] else
            const Spacer(),
          const SizedBox(width: 10),
          Text(
            _count(day.releases.length),
            maxLines: 1,
            style: AppTypography.sans(
              color: c.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
