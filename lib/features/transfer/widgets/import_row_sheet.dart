import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/content_rating_filter.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/conflict_fields.dart';
import 'package:mangabaka_app/features/transfer/widgets/series_picker.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Everything about one row: the values that differ, which series it is, and leaving it out.
Future<void> showImportRow(
  BuildContext context, {
  required ImportReview review,
  required ImportRow row,
  required String sourceName,
  required SeriesSearchService search,
}) {
  Widget sheet(MbHalfDrawer? drawer) => ImportRowSheet(
    review: review,
    row: row,
    sourceName: sourceName,
    search: search,
    drawer: drawer,
  );
  return prefersDialogSheet(context)
      ? showAdaptiveSheet<void>(context: context, builder: (_) => sheet(null))
      : showMbHalfDrawer<void>(
          context: context,
          builder: (_, drawer) => sheet(drawer),
        );
}

class ImportRowSheet extends StatefulWidget {
  final ImportReview review;
  final ImportRow row;
  final String sourceName;
  final SeriesSearchService search;
  final MbHalfDrawer? drawer;

  const ImportRowSheet({
    super.key,
    required this.review,
    required this.row,
    required this.sourceName,
    required this.search,
    this.drawer,
  });

  @override
  State<ImportRowSheet> createState() => _ImportRowSheetState();
}

class _ImportRowSheetState extends State<ImportRowSheet> {
  ImportReview get review => widget.review;
  ImportRow get row => widget.row;

  /// The one it is now first, then the other possibilities. Choosing one doesn't move it.
  late final List<Series> _series = _distinct([
    ?row.series,
    ?row.match?.series,
    ...?row.match?.candidates,
  ]);

  static List<Series> _distinct(Iterable<Series> all) {
    final ids = <String>{};
    return [
      for (final s in all)
        if (ids.add(s.id)) s,
    ];
  }

  Future<void> _search(BuildContext context) async {
    final picked = await showSeriesPicker(
      context,
      search: widget.search,
      initialQuery: row.entry.title,
    );
    if (picked == null || !mounted) return;
    if (!_series.any((s) => s.id == picked.id)) _series.insert(0, picked);
    review.pick(row, picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unwanted = ContentRatingFilter.excludedByPreference();
    return ListenableBuilder(
      listenable: review,
      builder: (context, _) => ListView(
        controller: widget.drawer?.scroll,
        shrinkWrap: widget.drawer == null,
        padding: EdgeInsets.fromLTRB(
          0,
          24,
          0,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              row.entry.title.isEmpty
                  ? row.series?.getDisplayTitle(
                          SettingsManager().defaultTitleLanguage,
                        ) ??
                        '#${row.entry.seriesId}'
                  : row.entry.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                color: c.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          MbReveal(
            child: row.differences.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    child: ConflictFields(
                      review: review,
                      row: row,
                      sourceName: widget.sourceName,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          for (final series in _series)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SeriesPickRow(
                key: ValueKey('candidate_${series.id}'),
                series: series,
                meta: SeriesLabels.summary(series),
                blurred:
                    series.id != row.series?.id &&
                    unwanted.contains(series.contentRating),
                trailing: PickMark(
                  on: series.id == row.series?.id && !row.isSkipped,
                  offIcon: Icons.circle_outlined,
                ),
                onTap: () => series.id == row.series?.id
                    ? review.setSkipped(row, false)
                    : review.pick(row, series),
              ),
            ),
          _action(
            context,
            key: 'row_search',
            icon: Icons.search_rounded,
            label: TransferLabels.tr('transfer_search_other'),
            onTap: () => _search(context),
          ),
          _action(
            context,
            key: 'row_skip',
            icon: row.isSkipped
                ? Icons.add_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            label: TransferLabels.tr(
              row.isSkipped ? 'transfer_unskip' : 'transfer_skip',
            ),
            onTap: () => review.setSkipped(row, !row.isSkipped),
          ),
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required String key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return ListTile(
      key: ValueKey(key),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: SizedBox(width: 36, child: Icon(icon, color: c.textMuted)),
      title: Text(
        label,
        style: AppTypography.sans(
          color: c.text,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: onTap,
    );
  }
}
