import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_library.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> addSeries(String id, {String? rating}) => db
      .into(db.seriesTable)
      .insert(
        SeriesTableCompanion.insert(
          id: id,
          title: 'Title $id',
          coverUrl: 'cover $id',
          description: '',
          contentRating: Value(rating),
        ),
      );

  Future<void> addEntry(String seriesId, String state) => db
      .into(db.libraryEntriesTable)
      .insert(
        LibraryEntriesTableCompanion.insert(
          id: 'entry $seriesId',
          state: state,
          seriesId: seriesId,
        ),
      );

  test('reads the library, and nothing that is only cached', () async {
    await addSeries('1', rating: 'safe');
    await addSeries('2');
    await addSeries('3');
    await addEntry('1', 'reading');
    await addEntry('2', 'dropped');

    final library = await ReminderLibrary(db).load();
    expect(library.keys, unorderedEquals(['1', '2']));
    final one = library['1']!;
    expect(one.state, 'reading');
    expect(one.title, 'Title 1');
    expect(one.coverUrl, 'cover 1');
    expect(one.contentRating, 'safe');
    expect(library['2']!.contentRating, '');
  });

  test('tells when an entry changes', () async {
    await addSeries('1');
    final changed = expectLater(ReminderLibrary(db).changes, emits(anything));
    await addEntry('1', 'reading');
    await changed;
  });
}
