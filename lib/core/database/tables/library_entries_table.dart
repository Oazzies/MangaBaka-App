import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/database/tables/series_table.dart';

class LibraryEntriesTable extends Table {
  TextColumn get id => text()();
  TextColumn get state => text()();
  TextColumn get note => text().nullable()();
  IntColumn get progressChapter => integer().nullable()();
  IntColumn get progressVolume => integer().nullable()();
  IntColumn get numberOfRereads => integer().nullable()();
  IntColumn get rating => integer().nullable()();
  IntColumn get priority => integer().nullable()();
  TextColumn get seriesId => text().references(SeriesTable, #id)();
  IntColumn get createdAtMs => integer().nullable()();
  IntColumn get updatedAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  List<Index> get indexes => [
    Index(
      'library_series_idx',
      'CREATE INDEX IF NOT EXISTS library_series_idx ON library_entries_table (series_id)',
    ),
    Index(
      'library_state_idx',
      'CREATE INDEX IF NOT EXISTS library_state_idx ON library_entries_table (state)',
    ),
  ];
}
