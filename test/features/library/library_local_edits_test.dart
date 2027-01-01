import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';

import 'library_crud_test_harness.dart';
import 'library_feed_fake.dart';

void main() {
  final h = LibraryCrudTestHarness();
  late LibraryFeedFake server;

  setUp(() async => server = await LibraryFeedFake.synced(h));
  tearDown(h.tearDown);

  for (final MapEntry(key: field, value: (value, edit))
      in libraryEdits.entries) {
    for (final deep in [true, false]) {
      final kind = deep ? 'a full scan' : 'a sync';
      test('$field edited during $kind stays', () async {
        await h.withServer(server.call, () => server.during(edit, deep: deep));
        final entry = await h.entryFor('42');
        expect(heldField(entry, field), value);
        expect(server.entries[42]![field], value);
        for (final other in libraryEdits.keys.where((f) => f != field)) {
          expect(
            heldField(entry, other),
            server.entries[42]![other],
            reason: other,
          );
        }
      });
    }

    test('$field still being saved when the page arrives stays', () async {
      server.answer = Completer();
      await h.withServer(
        server.call,
        () => server.during(edit, deep: true, awaited: false),
      );
      expect(heldField(await h.entryFor('42'), field), value);
    });
  }

  test('a tap after the sync counts on from the edit', () async {
    await h.withServer(server.call, () async {
      await server.during(libraryEdits['progress_chapter']!.$2, deep: true);
      final shown = (await h.entryFor('42'))!.progressChapter!;
      await h.service.updateLibraryEntryProgress(
        '42',
        progressChapter: shown + 1,
      );
    });
    expect(server.entries[42]!['progress_chapter'], 51);
  });

  test('completing with its chapters stays', () async {
    await h.withServer(
      server.call,
      () => server.during(
        (l) => l.updateLibraryEntryState(
          '42',
          'completed',
          totalChapters: 99,
          completeChapters: true,
        ),
        deep: true,
      ),
    );
    final entry = (await h.entryFor('42'))!;
    expect((entry.state, entry.progressChapter), ('completed', 99));
  });

  for (final deep in [true, false]) {
    test('an entry deleted meanwhile does not come back, deep $deep', () async {
      await h.withServer(
        server.call,
        () => server.during((l) => l.deleteEntry('42'), deep: deep),
      );
      expect(await h.entryFor('42'), isNull);
      expect(await h.entryFor('43'), isNotNull);
    });
  }

  test('only the edited field is kept, the page brings the rest', () async {
    server.entries[42]!.addAll({'rating': 80, 'note': 'from the website'});
    server.entries[43]!['progress_chapter'] = 30;
    await h.withServer(
      server.call,
      () => server.during(libraryEdits['progress_chapter']!.$2, deep: false),
    );
    final entry = (await h.entryFor('42'))!;
    expect(
      (entry.progressChapter, entry.rating, entry.note),
      (50, 80, 'from the website'),
    );
    expect((await h.entryFor('43'))!.progressChapter, 30);
  });

  test('an edit answered before the page was asked for is not kept', () async {
    server.page = null;
    await h.withServer(server.call, () async {
      await h.service.updateLibraryEntryProgress('42', progressChapter: 50);
      server.entries[42]!['progress_chapter'] = 60;
      await h.service.syncLibrary();
    });
    expect((await h.entryFor('42'))!.progressChapter, 60);
  });

  test('the page that was not taken whole is read again', () async {
    final before = await LibraryFeedFake.savedCursor();
    await h.withServer(server.call, () async {
      await server.during(libraryEdits['progress_chapter']!.$2, deep: false);
      expect(await LibraryFeedFake.savedCursor(), before);
      // Another device went further while that page was on its way.
      server.entries[42]!['progress_chapter'] = 60;
      await h.service.syncLibrary();
    });
    expect(server.cursors.last, before);
    expect((await h.entryFor('42'))!.progressChapter, 60);
    expect(await LibraryFeedFake.savedCursor(), isNot(before));
  });

  test('an edit that reaches the server after the page stays', () async {
    server.arrival = Completer();
    await h.withServer(server.call, () async {
      final write = libraryEdits['progress_chapter']!.$2(h.service);
      final sync = h.service.syncLibrary();
      await server.asked.future;
      server.page!.complete();
      await sync;
      server.arrival!.complete();
      await write;
    });
    expect((await h.entryFor('42'))!.progressChapter, 50);
  });

  test('pages after the one that was not taken whole come again too', () async {
    server.isPaged = true;
    final before = await LibraryFeedFake.savedCursor();
    await h.withServer(server.call, () async {
      await server.during(libraryEdits['progress_chapter']!.$2, deep: false);
      expect(server.cursors.skip(1), [before, 'half']);
      expect(await LibraryFeedFake.savedCursor(), before);
      await h.service.syncLibrary();
    });
    expect(server.cursors.skip(3), [before, 'half']);
    expect(await LibraryFeedFake.savedCursor(), isNot(before));
  });

  test('reaching the last chapter keeps the completed entry', () async {
    await SettingsManager().init();
    await SettingsManager().setAutoCompleteSeriesStatus(
      AutoCompleteProgressMode.always,
    );
    await h.withServer(
      server.call,
      () => server.during(
        (l) => l.updateLibraryEntryProgress('42', progressChapter: 99),
        deep: false,
      ),
    );
    final entry = (await h.entryFor('42'))!;
    expect(
      (entry.state, entry.progressChapter, entry.progressVolume),
      ('completed', 99, 9),
    );
  });

  test('completing alone takes the progress from the page', () async {
    server.entries[42]!['progress_chapter'] = 50;
    await h.withServer(
      server.call,
      () => server.during(
        (l) => l.updateLibraryEntryState('42', 'completed'),
        deep: false,
      ),
    );
    final entry = (await h.entryFor('42'))!;
    expect((entry.state, entry.progressChapter), ('completed', 50));
  });
}
