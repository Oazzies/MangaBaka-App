import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

typedef LibraryEdit = Future<void> Function(LibraryService library);

/// What each edit leaves under the field's name in the feed.
final libraryEdits = <String, (Object, LibraryEdit)>{
  'progress_chapter': (
    50,
    (l) => l.updateLibraryEntryProgress('42', progressChapter: 50),
  ),
  'progress_volume': (
    7,
    (l) => l.updateLibraryEntryProgress('42', progressVolume: 7),
  ),
  'rating': (90, (l) => l.updateLibraryEntryRating('42', 90)),
  'priority': (
    30,
    (l) => l.updateLibraryEntryPriority('42', ReadingPriority.high),
  ),
  'note': ('new', (l) => l.updateLibraryEntryNote('42', 'new')),
  'state': ('dropped', (l) => l.updateLibraryEntryState('42', 'dropped')),
};

Object? heldField(LibraryEntriesTableData? entry, String field) =>
    switch (field) {
      'state' => entry?.state,
      'progress_chapter' => entry?.progressChapter,
      'progress_volume' => entry?.progressVolume,
      'rating' => entry?.rating,
      'priority' => entry?.priority,
      _ => entry?.note,
    };

/// A library on the server. A page of the feed holds it as it was when asked for, and arrives once
/// [page] completes; a write lands once [arrival] completes, and is answered once [answer] does.
class LibraryFeedFake {
  LibraryFeedFake(this._harness);

  /// A harness that holds the whole library already, and the next page waiting.
  static Future<LibraryFeedFake> synced(LibraryCrudTestHarness h) async {
    await h.setUp();
    final server = LibraryFeedFake(h);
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
    return server;
  }

  final LibraryCrudTestHarness _harness;
  final entries = <int, Map<String, Object?>>{
    for (final id in [42, 43])
      id: {
        'id': 'entry-$id',
        'series_id': id,
        'state': 'reading',
        'progress_chapter': 10,
        'progress_volume': 2,
        'rating': 50,
        'priority': 20,
        'note': 'old',
        'list_ids': <int>[],
        'updated_at': '2026-01-01T00:00:00.000Z',
      },
  };

  /// Series the feed reports as taken out of the library.
  final removed = <int>{};
  Completer<void>? page;
  Completer<void>? arrival;
  Completer<void>? answer;
  Completer<void> asked = Completer();
  bool refuses = false;

  /// One entry a page.
  bool isPaged = false;
  final cursors = <String?>[];

  Future<http.Response> call(http.Request r) async {
    if (r.url.path.endsWith('/series/batch')) {
      final ids = r.url.queryParametersAll['id']!;
      return _json({
        'data': [
          for (final id in ids)
            {
              'id': int.parse(id),
              'title': 'Series $id',
              'status': 'completed',
              'total_chapters': '99',
              'final_volume': '9',
            },
        ],
      });
    }
    if (r.url.path.endsWith('/changes')) return _changes(r);
    await arrival?.future;
    final (isRefused, answered) = (refuses, answer?.future);
    final id = int.parse(r.url.pathSegments.last);
    if (!isRefused) {
      r.method == 'DELETE'
          ? entries.remove(id)
          : entries[id]!.addAll((jsonDecode(r.body) as Map).cast());
    }
    await answered;
    return http.Response('{}', isRefused ? 400 : 200);
  }

  Future<http.Response> _changes(http.Request r) async {
    final cursor = r.url.queryParameters['cursor'];
    cursors.add(cursor);
    final isFirst = isPaged && cursor != 'half';
    final shown = [
      for (final MapEntry(:key, :value) in entries.entries)
        if (!isPaged || isFirst == (key == 42)) value,
    ];
    final answer = _json({
      'data': [
        for (final e in shown)
          {'type': 'entry', 'action': 'upsert', 'revision': 1, 'current': e},
        for (final id in removed)
          {
            'type': 'entry',
            'action': 'delete',
            'revision': 2,
            'current': {'series_id': id},
          },
      ],
      'pagination': {
        'limit': 1000,
        'cursor': isFirst ? 'half' : 'after-${cursors.length}',
        'more': isFirst,
      },
    });
    if (!asked.isCompleted) asked.complete();
    await page?.future;
    return answer;
  }

  static http.Response _json(Object body) =>
      http.Response(jsonEncode(body), 200);

  static Future<String?> savedCursor() async =>
      (await SharedPreferences.getInstance()).getString(
        AppConstants.libraryCursorKey,
      );

  /// Runs [edit] while a page asked for before it is on its way.
  Future<void> during(
    LibraryEdit edit, {
    required bool deep,
    bool awaited = true,
  }) async {
    final sync = _harness.service.syncLibrary(deep: deep);
    await asked.future;
    final write = edit(_harness.service);
    awaited ? await write : await pumpEventQueue();
    if (!page!.isCompleted) page!.complete();
    await sync;
    if (answer?.isCompleted == false) answer!.complete();
    await write.catchError((Object _) {});
    page = null;
  }
}
