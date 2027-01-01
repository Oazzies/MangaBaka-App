import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

/// A library on the server. A page of the feed holds it as it was when asked for, and arrives once
/// [page] completes; a write lands at once, and is answered once [answer] completes.
class _Server {
  final entries = <int, Map<String, Object?>>{
    for (final id in [42, 43])
      id: {
        'id': 'entry-$id',
        'series_id': id,
        'state': 'reading',
        'progress_chapter': 10,
        'progress_volume': 2,
        'rating': 50,
        'note': 'old',
        'list_ids': <int>[],
        'updated_at': '2026-01-01T00:00:00.000Z',
      },
  };
  Completer<void>? page;
  Completer<void>? answer;
  Completer<void> asked = Completer();
  bool refuses = false;
  final cursors = <String?>[];

  Future<http.Response> call(http.Request r) async {
    if (r.url.path.endsWith('/series/batch')) {
      final ids = r.url.queryParametersAll['id']!;
      return _json({
        'data': [
          for (final id in ids) {'id': int.parse(id), 'title': 'Series $id'},
        ],
      });
    }
    if (r.url.path.endsWith('/changes')) return _changes(r);
    final id = int.parse(r.url.pathSegments.last);
    if (!refuses) {
      r.method == 'DELETE'
          ? entries.remove(id)
          : entries[id]!.addAll((jsonDecode(r.body) as Map).cast());
    }
    await answer?.future;
    return http.Response('{}', refuses ? 400 : 200);
  }

  Future<http.Response> _changes(http.Request r) async {
    cursors.add(r.url.queryParameters['cursor']);
    final answer = _json({
      'data': [
        for (final e in entries.values)
          {'type': 'entry', 'action': 'upsert', 'revision': 1, 'current': e},
      ],
      'pagination': {
        'limit': 1000,
        'cursor': 'after-${cursors.length}',
        'more': false,
      },
    });
    if (!asked.isCompleted) asked.complete();
    await page?.future;
    return answer;
  }

  static http.Response _json(Object body) =>
      http.Response(jsonEncode(body), 200);
}

typedef _Edit = Future<void> Function(LibraryService library);

void main() {
  final h = LibraryCrudTestHarness();
  late _Server server;

  setUp(() async {
    await h.setUp();
    server = _Server();
    SharedPreferences.setMockInitialValues({
      AppConstants.lastSyncKey: '2026-01-01T00:00:00.000Z',
      AppConstants.libraryCursorKey: 'saved',
      librarySeriesDataKey: librarySeriesDataVersion,
      libraryFeedDataKey: libraryFeedDataVersion,
    });
    await h.withServer(server.call, () => h.service.syncLibrary(deep: true));
    server
      ..asked = Completer()
      ..page = Completer();
  });
  tearDown(h.tearDown);

  Future<String?> savedCursor() async => (await SharedPreferences.getInstance())
      .getString(AppConstants.libraryCursorKey);

  /// Runs [edit] while a page asked for before it is on its way.
  Future<void> during(
    _Edit edit, {
    required bool deep,
    bool awaited = true,
  }) async {
    final sync = h.service.syncLibrary(deep: deep);
    await server.asked.future;
    final write = edit(h.service);
    if (awaited) await write;
    server.page!.complete();
    await sync;
    server.answer?.complete();
    await write.catchError((Object _) {});
    server.page = null;
  }

  Object? held(LibraryEntriesTableData? entry, String field) => switch (field) {
    'state' => entry?.state,
    'progress_chapter' => entry?.progressChapter,
    'progress_volume' => entry?.progressVolume,
    'rating' => entry?.rating,
    _ => entry?.note,
  };

  final edits = <String, (Object, _Edit)>{
    'progress_chapter': (
      50,
      (l) => l.updateLibraryEntryProgress('42', progressChapter: 50),
    ),
    'progress_volume': (
      7,
      (l) => l.updateLibraryEntryProgress('42', progressVolume: 7),
    ),
    'rating': (90, (l) => l.updateLibraryEntryRating('42', 90)),
    'note': ('new', (l) => l.updateLibraryEntryNote('42', 'new')),
    'state': ('dropped', (l) => l.updateLibraryEntryState('42', 'dropped')),
  };

  for (final MapEntry(key: field, value: (value, edit)) in edits.entries) {
    for (final deep in [true, false]) {
      final kind = deep ? 'a full scan' : 'a sync';
      test('$field edited during $kind stays', () async {
        await h.withServer(server.call, () => during(edit, deep: deep));
        final entry = await h.entryFor('42');
        expect(held(entry, field), value);
        expect(server.entries[42]![field], value);
        for (final other in edits.keys.where((f) => f != field)) {
          expect(held(entry, other), server.entries[42]![other], reason: other);
        }
      });
    }

    test('$field still being saved when the page arrives stays', () async {
      server.answer = Completer();
      await h.withServer(
        server.call,
        () => during(edit, deep: true, awaited: false),
      );
      expect(held(await h.entryFor('42'), field), value);
    });
  }

  test('a tap after the sync counts on from the edit', () async {
    await h.withServer(server.call, () async {
      await during(edits['progress_chapter']!.$2, deep: true);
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
      () => during(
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
        () => during((l) => l.deleteEntry('42'), deep: deep),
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
      () => during(edits['progress_chapter']!.$2, deep: false),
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
    final before = await savedCursor();
    await h.withServer(server.call, () async {
      await during(edits['progress_chapter']!.$2, deep: false);
      expect(await savedCursor(), before);
      // Another device went further while that page was on its way.
      server.entries[42]!['progress_chapter'] = 60;
      await h.service.syncLibrary();
    });
    expect(server.cursors.last, before);
    expect((await h.entryFor('42'))!.progressChapter, 60);
    expect(await savedCursor(), isNot(before));
  });

  test('a refused edit ends at what the server holds', () async {
    server.entries[42]!['progress_chapter'] = 12;
    server.refuses = true;
    await h.withServer(server.call, () async {
      final edit = edits['progress_chapter']!.$2;
      await during((l) => edit(l).catchError((Object _) {}), deep: false);
      await h.service.syncLibrary();
    });
    expect((await h.entryFor('42'))!.progressChapter, 12);
  });
}
