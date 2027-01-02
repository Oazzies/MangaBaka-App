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

  test('a v5 database gains the unsent edits and keeps its library', () async {
    final raw = sqlite3.openInMemory();
    final v5 = AppDatabase.forTesting(
      NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
    );
    await v5
        .into(v5.seriesTable)
        .insert(
          SeriesTableCompanion.insert(
            id: '42',
            title: 'Series 42',
            coverUrl: 'u',
            description: 'd',
          ),
        );
    await v5
        .into(v5.libraryEntriesTable)
        .insert(
          LibraryEntriesTableCompanion.insert(
            id: 'e42',
            state: 'reading',
            seriesId: '42',
          ),
        );
    await v5.close();
    // Everything version 5 had, and nothing it did not.
    raw
      ..execute('DROP TABLE unsent_edits_table;')
      ..execute('PRAGMA user_version = 5;');

    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final entry = await db.libraryEntriesDao.getEntryBySeriesId('42');
    expect(entry?.libraryEntry.state, 'reading');
    await db.unsentEditsDao.save(
      UnsentEditsTableCompanion.insert(
        seriesId: '42',
        field: 'progress_chapter',
        value: '6',
        base: '5',
        editedAtMs: 1,
      ),
    );
    final edit = (await db.unsentEditsDao.all()).single;
    expect((edit.value, edit.isWaiting, edit.sent), ('6', false, null));
    expect(raw.select('PRAGMA user_version').single.values.single, 7);
  });
}
