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

  test('refuses to add a NOT NULL column that has no default', () async {
    final raw = sqlite3.openInMemory();
    raw.execute(
      'CREATE TABLE series_table (id TEXT PRIMARY KEY, title TEXT, '
      'cover_url TEXT);',
    );
    raw.execute(
      'CREATE TABLE library_entries_table (id TEXT PRIMARY KEY, '
      'series_id TEXT, state TEXT);',
    );
    raw.execute('PRAGMA user_version = 3;');

    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);

    await expectLater(
      db.customSelect('SELECT 1').get(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('series_table.description'),
        ),
      ),
    );
  });
}
