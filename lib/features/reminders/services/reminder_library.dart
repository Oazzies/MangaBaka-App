import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';

/// The few columns of the local library that reminders are planned from.
class ReminderLibrary {
  final AppDatabase _db;

  ReminderLibrary(this._db);

  Future<Map<String, ReminderSeries>> load() async {
    final entries = _db.libraryEntriesTable;
    final series = _db.seriesTable;
    final query =
        _db.selectOnly(entries).join([
          innerJoin(series, series.id.equalsExp(entries.seriesId)),
        ])..addColumns([
          entries.seriesId,
          entries.state,
          series.title,
          series.coverUrl,
          series.contentRating,
        ]);
    return {
      for (final row in await query.get())
        row.read(entries.seriesId)!: ReminderSeries(
          id: row.read(entries.seriesId)!,
          state: row.read(entries.state)!,
          title: row.read(series.title)!,
          coverUrl: row.read(series.coverUrl)!,
          contentRating: row.read(series.contentRating) ?? '',
        ),
    };
  }

  Stream<void> get changes => _db.tableUpdates(
    TableUpdateQuery.onAllTables([_db.libraryEntriesTable, _db.seriesTable]),
  );
}
