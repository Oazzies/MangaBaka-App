import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';

/// The series the widget can show, from the local library.
class WidgetLibrary {
  WidgetLibrary(this._db);

  final AppDatabase _db;

  Future<List<LibraryEntry>> load() async {
    final entries = _db.libraryEntriesTable;
    final series = _db.seriesTable;
    final query = _db.select(entries).join([
      innerJoin(series, series.id.equalsExp(entries.seriesId)),
    ])..where(entries.state.isIn(const ['reading', 'rereading']));
    return [
      for (final row in await query.get())
        DbToApiMapper.libraryEntryFromDb(
          LibraryEntryWithSeries(
            libraryEntry: row.readTable(entries),
            series: row.readTable(series),
          ),
        ),
    ];
  }

  Stream<void> get changes => _db.tableUpdates(
    TableUpdateQuery.onAllTables([_db.libraryEntriesTable, _db.seriesTable]),
  );
}
