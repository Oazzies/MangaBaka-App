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

  Map<String, dynamic> feedEntry(
    String seriesId, {
    Object? createdAt,
    Object? updatedAt,
  }) => {
    'id': 'e$seriesId',
    'series_id': seriesId,
    'state': 'reading',
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  test(
    'a v4 database gains the entry date columns and keeps its library',
    () async {
      final raw = sqlite3.openInMemory();
      raw.execute('''
      CREATE TABLE series_table (
        id TEXT PRIMARY KEY, title TEXT, cover_url TEXT, description TEXT
      );
    ''');
      raw.execute('''
      CREATE TABLE library_entries_table (
        id TEXT PRIMARY KEY, state TEXT, note TEXT, progress_chapter INTEGER,
        progress_volume INTEGER, number_of_rereads INTEGER, rating INTEGER,
        series_id TEXT
      );
    ''');
      raw.execute(
        'INSERT INTO series_table (id, title, cover_url, description) '
        "VALUES ('42', 'Series 42', 'u', 'd');",
      );
      raw.execute(
        'INSERT INTO library_entries_table (id, series_id, state, progress_chapter) '
        "VALUES ('e42', '42', 'reading', 7);",
      );
      raw.execute('PRAGMA user_version = 4;');

      final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
      addTearDown(db.close);

      final before = await db.libraryEntriesDao.getEntryBySeriesId('42');
      expect(before?.libraryEntry.progressChapter, 7);
      expect(before?.libraryEntry.createdAtMs, isNull);
      expect(before?.libraryEntry.updatedAtMs, isNull);

      await db.libraryEntriesDao.applyFeedChanges(
        upserts: [feedEntry('42', updatedAt: '2026-11-20T08:30:00.123Z')],
        deletedSeriesIds: const [],
      );
      final after = await db.libraryEntriesDao.getEntryBySeriesId('42');
      expect(
        after?.libraryEntry.updatedAtMs,
        DateTime.utc(2026, 11, 20, 8, 30, 0, 123).millisecondsSinceEpoch,
      );
    },
  );

  test(
    'feed dates are stored as UTC milliseconds whatever the offset',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      for (final id in ['1', '2']) {
        await db
            .into(db.seriesTable)
            .insert(
              SeriesTableCompanion.insert(
                id: id,
                title: 'S$id',
                coverUrl: 'u',
                description: 'd',
              ),
            );
      }

      await db.libraryEntriesDao.applyFeedChanges(
        upserts: [
          feedEntry(
            '1',
            createdAt: '2025-04-01T14:00:00+02:00',
            updatedAt: '2026-11-20T08:30:00Z',
          ),
          feedEntry('2', updatedAt: 12345),
        ],
        deletedSeriesIds: const [],
      );

      final one = (await db.libraryEntriesDao.getEntryBySeriesId(
        '1',
      ))!.libraryEntry;
      expect(
        one.createdAtMs,
        DateTime.utc(2025, 4, 1, 12).millisecondsSinceEpoch,
      );
      expect(
        one.updatedAtMs,
        DateTime.utc(2026, 11, 20, 8, 30).millisecondsSinceEpoch,
      );
      final two = (await db.libraryEntriesDao.getEntryBySeriesId(
        '2',
      ))!.libraryEntry;
      expect(two.createdAtMs, isNull);
      expect(two.updatedAtMs, isNull);
    },
  );
}
