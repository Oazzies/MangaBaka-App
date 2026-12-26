import 'dart:convert';

import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';
import 'package:mangabaka_app/features/transfer/services/readers/status_words.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_columns.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

/// Any CSV or JSON file with one row per series.
abstract final class TableReader {
  static ImportTable csv(String text) {
    final rows = CsvText.parseAny(text);
    if (rows.isEmpty) return const ImportTable(columns: [], rows: []);
    final header = rows.first;
    final known = TableColumns.fromHeader(header, rows.sublist(1));
    if (known != null) return known;
    // No header row, so the first row is a series too and its first cell the title.
    return TableColumns.build(const [], [
      for (var i = 0; i < header.length; i++)
        i == 0 ? TableField.title : TableField.skip,
    ], rows);
  }

  static ImportTable json(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const TransferException('import_file_broken');
    }
    final list = decoded is Map
        ? decoded.values.whereType<List<Object?>>().firstOrNull
        : decoded;
    if (list is! List) throw const TransferException('import_file_failed');

    final keys = <String>{
      for (final item in list)
        if (item is Map) ...item.keys.map((k) => '$k'),
    }.toList();
    if (keys.isEmpty) {
      return TableColumns.build(
        const [],
        const [TableField.title],
        [
          for (final item in list)
            if (item is String) [item],
        ],
      );
    }
    final rows = [
      for (final item in list)
        if (item is Map) [for (final key in keys) item[key]],
    ];
    return TableColumns.fromHeader(keys, rows) ??
        TableColumns.build(
          keys,
          List.filled(keys.length, TableField.skip),
          rows,
        );
  }

  static List<ImportEntry> entries(ImportTable table) => [
    for (final row in table.rows) ?_entry(table, row),
  ];

  static ImportEntry? _entry(ImportTable table, List<Object?> row) {
    var title = '';
    int? seriesId;
    final ids = <TrackerSite, String>{};
    final values = <EntryField, Object?>{};
    var lists = const <String>[];

    for (final (i, column) in table.columns.indexed) {
      if (i >= row.length) break;
      final raw = row[i];
      switch (column.field) {
        case TableField.skip:
          break;
        case TableField.title:
          title = TableValues.text(raw);
        case TableField.mangaBakaId:
          seriesId = TableValues.mangaBakaId(raw) ?? seriesId;
        case TableField.links:
          for (final e in TableValues.idsIn(raw).entries) {
            ids.putIfAbsent(e.key, () => e.value);
          }
          if (TableValues.text(raw).contains('.')) {
            seriesId ??= TableValues.mangaBakaId(raw);
          }
        case TableField.lists:
          lists = TableValues.split(raw);
        case final field:
          if (field.site case final site?) {
            if (TableValues.siteId(site, raw) case final id?) ids[site] = id;
          } else if (field.entry case final entry?) {
            values[entry] = _value(table, entry, raw);
          }
      }
    }
    if (title.isEmpty && seriesId == null && ids.isEmpty) return null;
    return ImportEntry(
      title,
      seriesId: seriesId,
      ids: ids,
      values: EntryValues(values),
      lists: lists,
      ratingStep: 100 ~/ table.ratingScale,
    );
  }

  static Object? _value(ImportTable table, EntryField field, Object? raw) =>
      switch (field) {
        EntryField.state => StatusWords.stateOf(raw),
        EntryField.rating => switch (EntryValues.number(raw)) {
          final n? when n <= table.ratingScale => n * 100 / table.ratingScale,
          _ => null,
        },
        EntryField.startDate || EntryField.finishDate => TableValues.day(
          raw,
          monthFirst: table.monthFirst,
        ),
        EntryField.isPrivate => TableValues.yesNo(raw),
        EntryField.priority => TableValues.priority(raw),
        EntryField.note || EntryField.readLink => TableValues.text(raw),
        _ => raw,
      };
}
