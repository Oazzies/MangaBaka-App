import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// What a column of somebody's own CSV or JSON file holds.
enum TableField {
  skip,
  title,
  mangaBakaId,
  aniListId(site: TrackerSite.aniList),
  malId(site: TrackerSite.myAnimeList),
  mangaUpdatesId(site: TrackerSite.mangaUpdates),
  links,
  state(entry: EntryField.state),
  rating(entry: EntryField.rating),
  chapter(entry: EntryField.chapter),
  volume(entry: EntryField.volume),
  startDate(entry: EntryField.startDate),
  finishDate(entry: EntryField.finishDate),
  rereads(entry: EntryField.rereads),
  note(entry: EntryField.note),
  readLink(entry: EntryField.readLink),
  isPrivate(entry: EntryField.isPrivate),
  priority(entry: EntryField.priority),
  lists;

  const TableField({this.entry, this.site});

  final EntryField? entry;
  final TrackerSite? site;

  bool get identifiesSeries =>
      this == title || this == mangaBakaId || this == links || site != null;
}

class TableColumn {
  const TableColumn({
    required this.header,
    required this.field,
    this.sample = '',
  });

  final String header;
  final TableField field;
  final String sample;
}

/// A file with one row per series and the meaning of its columns, which the user can correct.
class ImportTable {
  const ImportTable({
    required this.columns,
    required this.rows,
    this.ratingScale = 100,
    this.monthFirst = false,
  });

  static const ratingScales = [5, 10, 100];

  final List<TableColumn> columns;
  final List<List<Object?>> rows;

  /// The highest rating the file can give.
  final int ratingScale;

  /// Whether 03/04/2024 is the 4th of March.
  final bool monthFirst;

  bool get isUsable => columns.any((c) => c.field.identifiesSeries);

  /// A field other than [TableField.skip] belongs to one column, so the old one lets go of it.
  ImportTable assign(int column, TableField field) => _with(
    columns: [
      for (final (i, c) in columns.indexed)
        TableColumn(
          header: c.header,
          sample: c.sample,
          field: i == column
              ? field
              : c.field == field
              ? TableField.skip
              : c.field,
        ),
    ],
  );

  ImportTable withRatingScale(int scale) => _with(ratingScale: scale);

  ImportTable withMonthFirst(bool value) => _with(monthFirst: value);

  ImportTable _with({
    List<TableColumn>? columns,
    int? ratingScale,
    bool? monthFirst,
  }) => ImportTable(
    columns: columns ?? this.columns,
    rows: rows,
    ratingScale: ratingScale ?? this.ratingScale,
    monthFirst: monthFirst ?? this.monthFirst,
  );
}
