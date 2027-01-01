import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_month_bars.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_card.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistics_section.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// What was read in a year, in two columns where they fit. Parts without anything stay away.
class YearInReviewBody extends StatelessWidget {
  static const double _twoColumnsFrom = 900;

  final YearInReview review;
  final String Function(String genre) genreLabel;
  final ValueChanged<String> onGenre;
  final ValueChanged<Series> onSeries;
  final ReadingMetricSwitchBuilder switchBuilder;

  const YearInReviewBody({
    super.key,
    required this.review,
    required this.genreLabel,
    required this.onGenre,
    required this.onSeries,
    required this.switchBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final (:genres, :rated) = review.highlights;
    final figures = [
      _Totals(review),
      if (review.months.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('reading_per_month'),
          card: true,
          child: _Months(months: review.months, switchBuilder: switchBuilder),
        ),
    ];
    final favourites = [
      if (genres.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('top_genres'),
          child: Column(
            children: [
              for (final genre in genres)
                StatisticBarRow(
                  name: genreLabel(genre.name),
                  label: l10n
                      .translate('series_count')
                      .replaceAll('{count}', '${genre.count}'),
                  share: genre.count / genres.first.count,
                  onTap: () => onGenre(genre.name),
                ),
            ],
          ),
        ),
      if (rated.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('highest_rated'),
          child: Column(
            children: [
              for (final s in rated)
                _RatedRow(
                  series: s.series,
                  rating: s.rating,
                  onTap: () => onSeries(s.series),
                ),
            ],
          ),
        ),
    ];
    return DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _twoColumnsFrom,
      builder: (context, wide) => wide && favourites.isNotEmpty
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: _column(figures)),
                const SizedBox(width: 32),
                Expanded(flex: 2, child: _column(favourites)),
              ],
            )
          : _column([...figures, ...favourites]),
    );
  }

  static Widget _column(List<Widget> sections) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, section) in sections.indexed) ...[
        if (i > 0) const SizedBox(height: 32),
        section,
      ],
    ],
  );
}

class _Totals extends StatelessWidget {
  static const double _gap = 16;

  final YearInReview review;

  const _Totals(this.review);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final cards = [
      for (final (icon, label, value) in [
        (Icons.check_circle, 'series_finished', review.finished),
        (Icons.article, 'chapters_read', review.chapters),
        (Icons.library_books, 'volumes_read', review.volumes),
      ])
        if (value.round() > 0)
          StatisticCard(
            icon: icon,
            label: l10n.translate(label),
            value: '${value.round()}',
          ),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return DerivedLayoutBuilder<int>(
      derive: (constraints) => switch (constraints.maxWidth / scale) {
        >= 480 => 3,
        >= 280 => 2,
        _ => 1,
      },
      builder: (context, columns) {
        final over = cards.length % columns;
        final rows = [
          if (over > 0) cards.sublist(0, over),
          for (var i = over; i < cards.length; i += columns)
            cards.sublist(i, i + columns),
        ];
        return Column(
          children: [
            for (final (r, row) in rows.indexed) ...[
              if (r > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  for (final (i, card) in row.indexed) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(child: card),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Months extends StatefulWidget {
  final List<ReadingMonth> months;
  final ReadingMetricSwitchBuilder switchBuilder;

  const _Months({required this.months, required this.switchBuilder});

  @override
  State<_Months> createState() => _MonthsState();
}

class _MonthsState extends State<_Months> {
  ReadingMetric? _metric;

  @override
  Widget build(BuildContext context) {
    final chapters = widget.months.any((m) => m.chapters > 0);
    final volumes = widget.months.any((m) => m.volumes > 0);
    final both = chapters && volumes;
    final metric = both
        ? _metric ?? ReadingMetric.chapters
        : chapters
        ? ReadingMetric.chapters
        : ReadingMetric.volumes;
    return ReadingMonthBars(
      months: widget.months,
      metric: metric,
      busiestFirst: true,
      trailing: both
          ? widget.switchBuilder(
              metric,
              (value) => setState(() => _metric = value),
            )
          : null,
    );
  }
}

class _RatedRow extends StatelessWidget {
  static const double _coverWidth = 48;

  final Series series;
  final int rating;
  final VoidCallback onTap;

  const _RatedRow({
    required this.series,
    required this.rating,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            MbCover(
              url: series.coverUrl,
              width: _coverWidth,
              radius: 8,
              memCacheWidth: WidgetUtils.decodeWidth(context, _coverWidth),
              blurred: WidgetUtils.isRatingBlurred(series.contentRating),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                series.displayTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.star_rounded, size: 18, color: c.star),
            const SizedBox(width: 4),
            Text(
              '$rating',
              style: AppTypography.display(color: c.text, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}
