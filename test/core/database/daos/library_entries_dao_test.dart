import 'package:drift/drift.dart' show TableUpdate;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    if (!GetIt.I.isRegistered<LoggingService>()) {
      GetIt.I.registerSingleton<LoggingService>(LoggingService());
    }
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test(
    'a watched query that fails later surfaces a DatabaseException',
    () async {
      final errors = <Object>[];
      final sub = db.libraryEntriesDao.watchAllEntriesWithSeries().listen(
        (_) {},
        onError: errors.add,
      );
      await pumpEventQueue();

      await db.customStatement('DROP TABLE series_table');
      db.notifyUpdates({TableUpdate.onTable(db.libraryEntriesTable)});
      await pumpEventQueue();

      expect(errors, isNotEmpty);
      expect(errors.first, isA<DatabaseException>());
      await sub.cancel();
    },
  );
}
