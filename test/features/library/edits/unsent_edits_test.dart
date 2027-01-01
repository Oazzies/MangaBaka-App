import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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

  for (final (field, changed, edits) in <(String, Object, List<LibraryEdit>)>[
    (
      'state',
      'completed',
      [
        (l) => l.updateLibraryEntryState('42', 'paused'),
        (l) => l.updateLibraryEntryState('42', 'reading'),
      ],
    ),
    (
      'note',
      'home',
      [
        (l) => l.updateLibraryEntryNote('42', 'train'),
        (l) => l.updateLibraryEntryNote('42', 'old'),
      ],
    ),
  ]) {
    test('a $field set back offline leaves the website alone', () async {
      h.onWebsite({field: changed}, later: false);
      await h.offline(() async {
        for (final edit in edits) {
          await edit(h.library);
        }
      });
      await h.reconnect();
      await expectBoth({field: changed});
      expect(h.puts, isEmpty);
    });
  }

  test('an edit that fails during a sync is compared before it is sent '
      'again', () async {
    h.onWebsite({'progress_chapter': 20}, later: false);
    h.server.isPaged = true;
    final put = Completer<http.Response>();
    final secondPage = Completer<void>();
    final secondAsked = Completer<void>();
    var puts = 0;
    await h.crud.withServer(
      (r) async {
        if (r.method == 'PUT') {
          return puts++ == 0 ? put.future : h.server.call(r);
        }
        if (r.url.queryParameters['cursor'] == 'half') {
          secondAsked.complete();
          await secondPage.future;
        }
        return h.server.call(r);
      },
      () async {
        final edit = tap(h.library, 11);
        await pumpEventQueue();
        final sync = h.library.syncLibrary(deep: true);
        await secondAsked.future;
        put.completeError(const SocketException('tunnel'));
        await edit;
        secondPage.complete();
        await sync;
        await h.library.waitingEditsDone;
      },
    );
    expect(puts, 1);
    expect(h.onServer['progress_chapter'], 20);

    h.server.isPaged = false;
    await h.reconnect();
    await expectBoth({'progress_chapter': 20});
  });

  test('an edit that starts to wait after its entry was read is compared '
      'first', () async {
    h.server.isPaged = true;
    final secondPage = Completer<void>();
    final secondAsked = Completer<void>();
    var puts = 0;
    await h.crud.withServer(
      (r) async {
        if (r.method == 'PUT') {
          if (puts++ == 0) throw const SocketException('tunnel');
          return h.server.call(r);
        }
        if (r.url.queryParameters['cursor'] == 'half') {
          secondAsked.complete();
          await secondPage.future;
        }
        return h.server.call(r);
      },
      () async {
        final sync = h.library.syncLibrary(deep: true);
        await secondAsked.future;
        h.onWebsite({'progress_chapter': 20}, later: false);
        await tap(h.library, 11);
        secondPage.complete();
        await sync;
        await h.library.waitingEditsDone;
      },
    );
    expect(puts, 1);

    h.server.isPaged = false;
    await h.reconnect();
    await expectBoth({'progress_chapter': 20});
  });

  test('a next sync that starts early does not clear what the last one has '
      'not compared', () async {
    final edits = h.library.unsentEdits..startRun();
    final run = edits.run;
    await edits.wait('42', const [EntryEdit.chapter]);
    edits.startRun();
    await edits.wait('43', const [EntryEdit.chapter]);
    expect(edits.isCompared('42', by: run), isFalse);
    expect(edits.isCompared('43', by: run), isFalse);
    expect(edits.isCompared('42', by: edits.run), isTrue);
    expect(edits.isCompared('43', by: edits.run), isFalse);
  });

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

  test('removed on the website stays removed while another series cannot be '
      'fetched', () async {
    await h.offline(() => tap(h.library, 11));
    h.server.entries
      ..[99] = {...h.server.entries[43]!, 'id': 'entry-99', 'series_id': 99}
      ..remove(42);
    await h.crud.withServer(
      (r) async => r.url.path.endsWith('/series/batch')
          ? http.Response('no series', 200)
          : h.server.call(r),
      () async {
        await h.library.syncLibrary(deep: true);
        await h.library.waitingEditsDone;
      },
    );
    expect(await h.crud.entryFor('42'), isNull);
    expect(await h.unsent(), isEmpty);
  });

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
