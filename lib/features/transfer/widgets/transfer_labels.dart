import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/palette/mb_palette.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';

/// How the import and export name and colour things, in one place for every size of screen.
abstract final class TransferLabels {
  static String tr(String key, [Map<String, Object> values = const {}]) {
    var text = LocalizationService().translate(key);
    values.forEach(
      (name, value) => text = text.replaceAll('{$name}', '$value'),
    );
    return text;
  }

  /// [key] with `_one` behind it for a single one.
  static String count(String key, int n) =>
      tr(n == 1 ? '${key}_one' : key, {'count': n});

  static String kind(RowKind kind) => tr(switch (kind) {
    RowKind.conflict => 'transfer_kind_conflict',
    RowKind.choose => 'transfer_kind_choose',
    RowKind.notFound => 'transfer_kind_not_found',
    RowKind.failed => 'transfer_kind_failed',
    RowKind.added => 'transfer_kind_new',
    RowKind.fills => 'transfer_kind_updated',
    RowKind.same => 'transfer_kind_same',
    RowKind.repeated => 'transfer_kind_repeated',
    RowKind.skipped => 'transfer_kind_skipped',
    RowKind.pending => 'import_matching',
  });

  static IconData kindIcon(RowKind kind) => switch (kind) {
    RowKind.conflict => Icons.compare_arrows_rounded,
    RowKind.choose => Icons.help_outline_rounded,
    RowKind.notFound => Icons.search_off_rounded,
    RowKind.failed => Icons.wifi_off_rounded,
    RowKind.added => Icons.add_circle_outline_rounded,
    RowKind.fills => Icons.edit_outlined,
    RowKind.same => Icons.check_rounded,
    RowKind.repeated => Icons.copy_rounded,
    RowKind.skipped => Icons.remove_circle_outline_rounded,
    RowKind.pending => Icons.more_horiz_rounded,
  };

  static Color kindColor(MbPalette c, RowKind kind) => switch (kind) {
    RowKind.conflict => c.warning,
    RowKind.choose => c.info,
    RowKind.failed || RowKind.notFound => c.error,
    RowKind.added => c.success,
    RowKind.fills => c.accent,
    _ => c.textMuted,
  };

  static String field(EntryField field) => tr(switch (field) {
    EntryField.state => 'status',
    EntryField.chapter => 'chapter',
    EntryField.volume => 'upcoming_volume',
    EntryField.rating => 'rating',
    EntryField.rereads => 'rereads',
    EntryField.startDate => 'transfer_field_started',
    EntryField.finishDate => 'transfer_field_finished',
    EntryField.note => 'work_note',
    EntryField.readLink => 'transfer_field_link',
    EntryField.isPrivate => 'lists_private',
    EntryField.priority => 'transfer_field_priority',
  });

  static String value(EntryField field, Object? value) => switch (value) {
    null => '–',
    final bool b => tr(b ? 'transfer_yes' : 'transfer_no'),
    _ when field == EntryField.state => tr('$value'),
    _ when field == EntryField.startDate || field == EntryField.finishDate =>
      switch (DateTime.tryParse('$value')) {
        final date? => AppDateUtils.formatDay(date),
        null => '$value',
      },
    _ => '$value',
  };

  static String format(ExportFormat format) => switch (format) {
    ExportFormat.mangaBaka => tr('export_format_mb'),
    ExportFormat.myAnimeList => 'MyAnimeList',
    ExportFormat.csv => tr('export_format_csv'),
    ExportFormat.plain => tr('export_format_plain'),
  };

  static IconData formatIcon(ExportFormat format) => switch (format) {
    ExportFormat.mangaBaka => Icons.inventory_2_outlined,
    ExportFormat.myAnimeList => Icons.swap_horiz_rounded,
    ExportFormat.csv => Icons.table_chart_outlined,
    ExportFormat.plain => Icons.notes_rounded,
  };
}
