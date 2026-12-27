import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

class ImportRowTile extends StatelessWidget {
  final ImportReview review;
  final ImportRow row;
  final VoidCallback onTap;

  const ImportRowTile({
    super.key,
    required this.review,
    required this.row,
    required this.onTap,
  });

  static const double _coverWidth = 40;

  static String titleOf(ImportRow row) =>
      row.series?.getDisplayTitle(SettingsManager().defaultTitleLanguage) ??
      row.entry.title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kind = review.kindOf(row);
    final series = row.series;
    final title = titleOf(row);
    final settled =
        kind == RowKind.same ||
        kind == RowKind.repeated ||
        kind == RowKind.skipped;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            Opacity(
              opacity: settled ? 0.5 : 1,
              child: series == null
                  ? Container(
                      width: _coverWidth,
                      height: _coverWidth * 1.5,
                      decoration: BoxDecoration(
                        color: c.surfaceRaised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        TransferLabels.kindIcon(kind),
                        size: 18,
                        color: c.textMuted,
                      ),
                    )
                  : MbCover(
                      url: series.coverUrl,
                      width: _coverWidth,
                      radius: 8,
                      memCacheWidth: 120,
                      blurred: WidgetUtils.isRatingBlurred(
                        series.contentRating,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: settled ? c.textMuted : c.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (series != null &&
                      row.entry.title.isNotEmpty &&
                      row.entry.title != title)
                    Text(
                      row.entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        color: c.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  const SizedBox(height: 2),
                  _summary(context, kind),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _mark(context, kind),
          ],
        ),
      ),
    );
  }

  Widget _mark(BuildContext context, RowKind kind) {
    final c = context.colors;
    final resolved = kind == RowKind.conflict && row.isResolved;
    return Icon(
      resolved ? Icons.check_circle_rounded : TransferLabels.kindIcon(kind),
      size: 20,
      color: resolved ? c.accent : TransferLabels.kindColor(c, kind),
    );
  }

  Widget _summary(BuildContext context, RowKind kind) {
    final c = context.colors;
    final muted = AppTypography.sans(color: c.textMuted, fontSize: 13);
    final resolved = kind == RowKind.conflict && row.isResolved;
    final state = kind == RowKind.added
        ? review.resultOf(row).state
        : kind == RowKind.fills || resolved
        ? row.changes.state
        : null;
    final parts = switch (kind) {
      RowKind.added => _parts(row.entry.values, row.entry.values.toldFields),
      RowKind.fills => [
        ..._parts(row.changes),
        for (final list in review.listsOf(row)) '+ $list',
      ],
      RowKind.conflict when resolved => [
        if (row.changes.isEmpty)
          TransferLabels.tr('transfer_keep_library')
        else
          ..._parts(row.changes),
      ],
      RowKind.conflict => [
        for (final d in row.conflicts)
          '${TransferLabels.field(d.field)} '
              '${TransferLabels.value(d.field, d.library)} → '
              '${TransferLabels.value(d.field, d.imported)}',
      ],
      RowKind.choose => [
        TransferLabels.count(
          'transfer_n_candidates',
          row.match?.candidates.length ?? 0,
        ),
      ],
      _ => [TransferLabels.kind(kind)],
    };
    return Text.rich(
      TextSpan(
        style: muted,
        children: [
          if (state != null)
            TextSpan(
              text: TransferLabels.tr(state),
              style: TextStyle(
                color: c.forState(state),
                fontWeight: FontWeight.w600,
              ),
            ),
          if (state != null && parts.isNotEmpty) const TextSpan(text: ' · '),
          TextSpan(text: parts.join(' · ')),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  static List<String> _parts(
    EntryValues values, [
    Iterable<EntryField>? fields,
  ]) => [
    for (final field in fields ?? values.fields)
      if (field != EntryField.state)
        field == EntryField.note
            ? TransferLabels.field(field)
            : '${TransferLabels.field(field)} '
                  '${TransferLabels.value(field, values[field])}',
  ];
}
