import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'library_crud_test_harness.dart';
import 'library_feed_fake.dart';

void main() {
  final h = LibraryCrudTestHarness();
  late LibraryFeedFake server;

  const website = {
    'state': 'paused',
    'progress_chapter': 12,
    'progress_volume': 5,
    'rating': 80,
    'note': 'from the website',
  };

  setUp(() async {
    server = await LibraryFeedFake.synced(h);
    server.entries[42]!.addAll(website);
    server.refuses = true;
  });
  tearDown(h.tearDown);

  Future<Map<String, Object?>> heldNow() async {
    final entry = await h.entryFor('42');
    return {for (final field in website.keys) field: heldField(entry, field)};
  }

  final refused = <String, LibraryEdit>{
    for (final MapEntry(:key, :value) in libraryEdits.entries) key: value.$2,
    'a deletion': (l) => l.deleteEntry('42'),
  };
  for (final MapEntry(key: what, value: edit) in refused.entries) {
    for (final late in [false, true]) {
      final moment = late ? 'after' : 'before';
      test('$what $moment the page leaves what the page holds', () async {
        if (late) server.answer = Completer();
        await h.withServer(server.call, () async {
          await server.during(
            (l) => edit(l).catchError((Object _) {}),
            deep: false,
            awaited: !late,
          );
          expect(await heldNow(), website);
          await pumpEventQueue(times: 200);
        });
        expect(await heldNow(), website);
        expect(server.cursors, hasLength(late ? 3 : 2));
        expect(
          await LibraryFeedFake.savedCursor(),
          'after-${server.cursors.length}',
        );
      });
    }
  }

  test('a second tap goes back to the first, not to the page', () async {
    server.refuses = false;
    await h.withServer(server.call, () async {
      await server.during((l) async {
        await l.updateLibraryEntryProgress('42', progressChapter: 20);
        server
          ..refuses = true
          ..answer = Completer()
          ..page!.complete();
        final second = l.updateLibraryEntryProgress('42', progressChapter: 21);
        while (h.service.syncStatus.value.isSyncing) {
          await pumpEventQueue();
        }
        server.answer!.complete();
        await second.catchError((Object _) {});
      }, deep: false);
      expect((await h.entryFor('42'))!.progressChapter, 20);
      await pumpEventQueue(times: 200);
    });
    expect((await h.entryFor('42'))!.progressChapter, 20);
  });

  test('a tap refused after a later edit leaves that one alone', () async {
    final tapAnswer = server.answer = Completer();
    await h.withServer(server.call, () async {
      final sync = h.service.syncLibrary();
      await server.asked.future;
      final tap = h.service
          .updateLibraryEntryProgress('42', progressChapter: 11)
          .catchError((Object _) {});
      await pumpEventQueue();
      server.page!.complete();
      await sync;

      server
        ..refuses = false
        ..answer = null
        ..asked = Completer()
        ..page = Completer();
      await h.service.updateLibraryEntryState(
        '42',
        'completed',
        totalChapters: 99,
        completeChapters: true,
      );
      final next = h.service.syncLibrary();
      await server.asked.future;
      tapAnswer.complete();
      await tap;
      expect((await h.entryFor('42'))!.progressChapter, 99);

      server.page!.complete();
      await next;
      await pumpEventQueue(times: 200);
    });
    expect((await h.entryFor('42'))!.progressChapter, 99);
  });
}
