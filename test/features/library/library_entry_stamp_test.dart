import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();
  const earlier = 1000;

  setUp(h.setUp);
  tearDown(h.tearDown);

  Future<void> backdate() => h.db.libraryEntriesDao.editEntry(
    '42',
    const LibraryEntriesTableCompanion(updatedAtMs: Value(earlier)),
  );

  Future<void> seedStamped() async {
    await h.seedEntry('42', chapter: 5);
    await backdate();
  }

  Future<int?> stamp() async => (await h.entryFor('42'))!.updatedAtMs;

  test('an accepted progress update marks the entry as just updated', () async {
    await seedStamped();
    final before = DateTime.now().millisecondsSinceEpoch;

    await h.withServer(
      (_) async => http.Response('{}', 200),
      () => h.service.updateLibraryEntryProgress('42', progressChapter: 6),
    );

    expect(await stamp(), greaterThanOrEqualTo(before));
  });

  test('a rejected progress update restores the earlier stamp', () async {
    await seedStamped();

    await expectLater(
      h.withServer(
        (_) async => http.Response('boom', 500),
        () => h.service.updateLibraryEntryProgress('42', progressChapter: 6),
      ),
      throwsA(isA<ApiException>()),
    );

    expect((await h.entryFor('42'))!.progressChapter, 5);
    expect(await stamp(), earlier);
  });

  test('state, rating and note edits each mark the entry', () async {
    await seedStamped();
    final before = DateTime.now().millisecondsSinceEpoch;
    Future<void> accepted(Future<void> Function() edit) =>
        h.withServer((_) async => http.Response('{}', 200), edit);

    await accepted(() => h.service.updateLibraryEntryRating('42', 80));
    expect(await stamp(), greaterThanOrEqualTo(before));

    await backdate();
    await accepted(() => h.service.updateLibraryEntryNote('42', 'Hi'));
    expect(await stamp(), greaterThanOrEqualTo(before));

    await backdate();
    await accepted(() => h.service.updateLibraryEntryState('42', 'paused'));
    expect(await stamp(), greaterThanOrEqualTo(before));
  });
}
