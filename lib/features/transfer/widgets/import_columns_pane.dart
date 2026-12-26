import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_notice.dart';

/// Which column of somebody's own file holds what.
class ImportColumnsPane extends StatelessWidget {
  final ImportTable table;

  /// How many series the file holds with the columns as they are.
  final int entries;
  final String? errorKey;
  final ValueChanged<ImportTable> onChanged;
  final VoidCallback onContinue;

  const ImportColumnsPane({
    super.key,
    required this.table,
    required this.entries,
    required this.errorKey,
    required this.onChanged,
    required this.onContinue,
  });

  static String nameOf(TableField field) => switch (field) {
    TableField.skip => TransferLabels.tr('transfer_column_skip'),
    TableField.title => TransferLabels.tr('transfer_column_title'),
    TableField.mangaBakaId => 'MangaBaka ID',
    TableField.aniListId => 'AniList ID',
    TableField.malId => 'MyAnimeList ID',
    TableField.mangaUpdatesId => 'MangaUpdates ID',
    TableField.links => TransferLabels.tr('transfer_column_links'),
    TableField.lists => TransferLabels.tr('lists'),
    _ => TransferLabels.field(field.entry!),
  };

  @override
  Widget build(BuildContext context) {
    bool has(EntryField field) =>
        table.columns.any((c) => c.field.entry == field);
    final hasDates = has(EntryField.startDate) || has(EntryField.finishDate);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              TransferNotice(
                text: switch (errorKey) {
                  null => null,
                  final key => TransferLabels.tr(key),
                },
                padding: const EdgeInsets.only(bottom: 12),
              ),
              for (final (i, column) in table.columns.indexed)
                MbEntrance(
                  index: i,
                  child: _ColumnRow(
                    key: ValueKey('column_$i'),
                    column: column,
                    onChanged: (field) => onChanged(table.assign(i, field)),
                  ),
                ),
              if (has(EntryField.rating) || hasDates)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (has(EntryField.rating))
                        MbDropdown<int>(
                          key: const ValueKey('column_scale'),
                          label: TransferLabels.tr('transfer_rating_scale'),
                          icon: Icons.star_outline_rounded,
                          value: table.ratingScale,
                          options: [
                            for (final scale in ImportTable.ratingScales)
                              (scale, '1–$scale'),
                          ],
                          onChanged: (scale) =>
                              onChanged(table.withRatingScale(scale)),
                        ),
                      if (hasDates)
                        MbDropdown<bool>(
                          key: const ValueKey('column_dates'),
                          label: TransferLabels.tr('transfer_date_order'),
                          icon: Icons.calendar_today_rounded,
                          value: table.monthFirst,
                          options: [
                            (false, TransferLabels.tr('transfer_day_first')),
                            (true, TransferLabels.tr('transfer_month_first')),
                          ],
                          onChanged: (monthFirst) =>
                              onChanged(table.withMonthFirst(monthFirst)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: MbPrimaryButton(
              key: const ValueKey('columns_continue'),
              label: TransferLabels.count('transfer_match_n', entries),
              onPressed: table.isUsable && entries > 0 ? onContinue : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _ColumnRow extends StatelessWidget {
  final TableColumn column;
  final ValueChanged<TableField> onChanged;

  const _ColumnRow({super.key, required this.column, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final skipped = column.field == TableField.skip;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: skipped ? 0.5 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    column.header,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: c.text,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (column.sample.isNotEmpty)
                    Text(
                      column.sample,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        color: c.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: MbDropdown<TableField>(
              label: column.header,
              icon: skipped
                  ? Icons.remove_circle_outline_rounded
                  : Icons.check_rounded,
              value: column.field,
              showLabel: false,
              options: [
                for (final field in TableField.values)
                  (field, ImportColumnsPane.nameOf(field)),
              ],
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
