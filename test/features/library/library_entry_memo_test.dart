import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  test('every reader shares the same mapped list', () async {
    await h.seedEntry('1');
    final a = <List<LibraryEntry>>[];
    final b = <List<LibraryEntry>>[];
    final subA = h.service.watchEntriesFromDb().listen(a.add);
    final subB = h.service.watchEntriesFromDb().listen(b.add);
    await pumpEventQueue();

    expect(a.last, hasLength(1));
    expect(identical(a.last, b.last), isTrue);
    await subA.cancel();
    await subB.cancel();
  });

  test('a late reader gets the current list at once', () async {
    await h.seedEntry('1');
    final first = h.service.watchEntriesFromDb().listen((_) {});
    await pumpEventQueue();

    final late = await h.service.watchEntriesFromDb().first;

    expect(late, hasLength(1));
    await first.cancel();
  });

  test('a write re-maps only the row it changed', () async {
    await h.seedEntry('1');
    await h.seedEntry('2');
    final seen = <List<LibraryEntry>>[];
    final sub = h.service.watchEntriesFromDb().listen(seen.add);
    await pumpEventQueue();

    await (h.db.update(h.db.libraryEntriesTable)
          ..where((t) => t.seriesId.equals('2')))
        .write(const LibraryEntriesTableCompanion(rating: Value(8)));
    await pumpEventQueue();

    LibraryEntry of(List<LibraryEntry> list, String id) =>
        list.firstWhere((e) => e.series.id == id);
    expect(identical(of(seen.first, '1'), of(seen.last, '1')), isTrue);
    expect(of(seen.last, '2').rating, 8);
    await sub.cancel();
  });
}
