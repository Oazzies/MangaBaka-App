import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
  });

  test('edits whose entry may still come back outlast the others without '
      'one', () async {
    for (final id in const ['1', '2', '3']) {
      await db.unsentEditsDao.save(
        UnsentEditsTableCompanion.insert(
          seriesId: id,
          field: 'rating',
          value: '80',
          base: '70',
          editedAtMs: 1,
        ),
      );
    }
    await db
        .into(db.seriesTable)
        .insert(
          SeriesTableCompanion.insert(
            id: '1',
            title: 'Series',
            coverUrl: '',
            description: '',
          ),
        );
    await db
        .into(db.libraryEntriesTable)
        .insert(
          LibraryEntriesTableCompanion.insert(
            id: 'entry-1',
            seriesId: '1',
            state: 'reading',
          ),
        );

    await db.unsentEditsDao.removeWithoutEntry(except: {'2'});
    final left = [for (final e in await db.unsentEditsDao.all()) e.seriesId];
    expect(left, unorderedEquals(['1', '2']));
  });
}
