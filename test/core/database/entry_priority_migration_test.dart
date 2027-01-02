import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  setUp(() {
    if (!GetIt.I.isRegistered<LoggingService>()) {
      GetIt.I.registerSingleton<LoggingService>(LoggingService());
    }
  });

  test('a v6 database gains the priority and keeps its library and unsent '
      'edits', () async {
    final raw = sqlite3.openInMemory();
    final v6 = AppDatabase.forTesting(
      NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
    );
    await v6
        .into(v6.seriesTable)
        .insert(
          SeriesTableCompanion.insert(
            id: '42',
            title: 'Series 42',
            coverUrl: 'u',
            description: 'd',
          ),
        );
    await v6
        .into(v6.libraryEntriesTable)
        .insert(
          LibraryEntriesTableCompanion.insert(
            id: 'e42',
            state: 'plan_to_read',
            seriesId: '42',
          ),
        );
    await v6.unsentEditsDao.save(
      UnsentEditsTableCompanion.insert(
        seriesId: '42',
        field: 'progress_chapter',
        value: '6',
        base: '5',
        editedAtMs: 1,
      ),
    );
    await v6.close();
    // Everything version 6 had, and nothing it did not.
    raw
      ..execute('ALTER TABLE library_entries_table DROP COLUMN priority;')
      ..execute('PRAGMA user_version = 6;');

    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final before = await db.libraryEntriesDao.getEntryBySeriesId('42');
    expect(before?.libraryEntry.state, 'plan_to_read');
    expect(before?.libraryEntry.priority, isNull);
    expect((await db.unsentEditsDao.all()).single.value, '6');
    expect(raw.select('PRAGMA user_version').single.values.single, 7);

    await db.libraryEntriesDao.applyFeedChanges(
      upserts: [
        {
          'id': 'e42',
          'series_id': '42',
          'state': 'plan_to_read',
          'priority': 30,
        },
      ],
      deletedSeriesIds: const [],
    );
    final after = await db.libraryEntriesDao.getEntryBySeriesId('42');
    expect(after?.libraryEntry.priority, 30);
  });
}
