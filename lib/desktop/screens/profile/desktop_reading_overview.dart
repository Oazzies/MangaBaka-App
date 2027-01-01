import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/number_utils.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';

class DesktopReadingOverview extends StatelessWidget {
  final LibraryTotals totals;
  final bool twoColumns;

  /// The newest year that can be looked back on. Null when there is none yet.
  final int? reviewYear;
  final ValueChanged<int> onReview;

  const DesktopReadingOverview({
    super.key,
    required this.totals,
    required this.twoColumns,
    required this.reviewYear,
    required this.onReview,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final rows = [
      for (final (icon, label, value) in [
        (
          Icons.book_rounded,
          'total_series',
          NumberUtils.formatCount(totals.totalSeries),
        ),
        (
          Icons.article_rounded,
          'chapters_read',
          NumberUtils.formatCount(totals.chaptersRead),
        ),
        (
          Icons.library_books_rounded,
          'volumes_read',
          NumberUtils.formatCount(totals.volumesRead),
        ),
        (Icons.star_rounded, 'mean_score', totals.meanScore.toStringAsFixed(1)),
        (
          Icons.check_circle_rounded,
          'completion',
          '${totals.completionRate.toStringAsFixed(1)}%',
        ),
        (
          Icons.flag_rounded,
          'finish_rate',
          '${totals.finishRate.toStringAsFixed(1)}%',
        ),
        (
          Icons.replay_rounded,
          'total_rereads',
          NumberUtils.formatCount(totals.totalRereads),
        ),
      ])
        _Row(
          icon: icon,
          label: l10n.translate(label),
          trailing: Text(
            value,
            maxLines: 1,
            style: AppTypography.display(
              color: context.colors.text,
              fontSize: 22,
            ),
          ),
        ),
      if (reviewYear case final year?)
        DesktopHoverSurface(
          onTap: () => onReview(year),
          borderRadius: BorderRadius.circular(10),
          child: _Row(
            icon: Icons.insights_rounded,
            label: yearInReviewTitle(year),
            trailing: Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: context.colors.text,
            ),
          ),
        ),
    ];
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
                Expanded(child: _column(context, rows.sublist(0, split))),
                const SizedBox(width: 40),
                Expanded(child: _column(context, rows.sublist(split))),
              ],
            )
          else
            _column(context, rows),
        ],
      ),
    );
  }

  static Widget _column(BuildContext context, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) Divider(height: 1, color: context.colors.border),
        row,
      ],
    ],
  );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget trailing;

  const _Row({required this.icon, required this.label, required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.colors.textMuted),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.displayLabel(
                color: context.colors.textMuted,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}
