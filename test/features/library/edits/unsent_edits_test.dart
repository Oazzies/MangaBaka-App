import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';

import '../library_feed_fake.dart';
import 'offline_harness.dart';

void main() {
  final h = OfflineHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  Future<void> tap(LibraryService l, int chapter) =>
      l.updateLibraryEntryProgress('42', progressChapter: chapter);

  Future<void> expectBoth(Map<String, Object?> expected) async {
    expect(
      h.onServer,
      containsPair(expected.keys.single, expected.values.single),
    );
    expect(await h.shown(), h.onServer);
    expect(await h.unsent(), isEmpty);
  }

  test('different fields changed in both places both stay', () async {
    await h.offline(() => tap(h.library, 11));
    h.onWebsite({'rating': 80, 'state': 'paused'}, later: true);
    await h.reconnect();
    expect(
      h.onServer,
      allOf(
        containsPair('progress_chapter', 11),
        containsPair('rating', 80),
        containsPair('state', 'paused'),
      ),
    );
    expect(await h.shown(), h.onServer);
  });

  for (final later in const [true, false]) {
    final when = later ? 'later' : 'earlier';
    test('a status set $when on the website', () async {
      await h.offline(() => h.library.updateLibraryEntryState('42', 'paused'));
      h.onWebsite({'state': 'dropped'}, later: later);
      await h.reconnect();
      await expectBoth({'state': later ? 'dropped' : 'paused'});
    });

    test(
      'a note written $when on the website stays with the own one',
      () async {
        await h.offline(() => h.library.updateLibraryEntryNote('42', 'train'));
        h.onWebsite({'note': 'home'}, later: later);
        await h.reconnect();
        await expectBoth({'note': 'home\n\ntrain'});
      },
    );

    test('a chapter further on the website stands, set $when', () async {
      await h.offline(() => tap(h.library, 11));
      h.onWebsite({'progress_chapter': 15}, later: later);
      await h.reconnect();
      await expectBoth({'progress_chapter': 15});
      expect(h.puts, isEmpty);
    });
  }

  test('a full refresh does not undo or repeat a waiting edit', () async {
    await h.offline(() => tap(h.library, 11));
    await h.run(() async {
      await h.library.syncLibrary(deep: true);
      await h.library.waitingEditsDone;
    });
    await expectBoth({'progress_chapter': 11});
    expect(h.puts, hasLength(1));
  });

  for (final deep in const [true, false]) {
    test('removed on the website stays removed, full scan: $deep', () async {
      await h.offline(() => tap(h.library, 11));
      h.server.entries.remove(42);
      if (!deep) h.server.removed.add(42);
      await h.run(() async {
        await h.library.syncLibrary(deep: deep);
        await h.library.waitingEditsDone;
      });
      expect(await h.crud.entryFor('42'), isNull);
      expect(h.puts, isEmpty);
      expect(await h.unsent(), isEmpty);
    });
  }

  test(
    'an edit cut off by closing the app is sent after the restart',
    () async {
      await h.offline(() => tap(h.library, 11));
      await h.db.customStatement(
        'UPDATE unsent_edits_table SET is_waiting = 0',
      );
      final restarted = LibraryService(auth: h.crud.auth, database: h.db);
      h.crud.service = restarted;
      await h.db.unsentEditsDao.markAllWaiting();
      await h.reconnect();
      await expectBoth({'progress_chapter': 11});
    },
  );

  test('edits outlive the local library being fetched again', () async {
    await h.offline(() => tap(h.library, 11));
    await h.library.clearLibrary();
    expect(await h.crud.entryFor('42'), isNull);
    await h.reconnect();
    await expectBoth({'progress_chapter': 11});
  });

  test('a note met by a page before it went out is sent merged', () async {
    h.onWebsite({'note': 'home'}, later: true);
    await h.run(() async {
      await h.library.unsentEdits.save(
        '42',
        (_) => {EntryEdit.note: 'train'},
        account: null,
        isUnreachable: false,
      );
      await h.library.syncLibrary();
      await h.library.waitingEditsDone;
    });
    await expectBoth({'note': 'home\n\ntrain'});
  });

  for (final field in libraryEdits.keys) {
    test('$field changed on the website alone is taken', () async {
      h.onWebsite({field: libraryEdits[field]!.$1}, later: true);
      await h.reconnect();
      await expectBoth({field: libraryEdits[field]!.$1});
      expect(h.puts, isEmpty);
    });
  }
}
