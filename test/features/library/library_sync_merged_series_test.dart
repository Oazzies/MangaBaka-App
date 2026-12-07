import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

/// The batch lookup leaves merged and deleted series out, but the change feed
/// keeps their library entries until it deletes them.
void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  Map<String, dynamic> entryItem(int seriesId) => {
    'type': 'entry',
    'action': 'upsert',
    'revision': 1,
    'current': {
      'id': 1000 + seriesId,
      'series_id': seriesId,
      'state': 'reading',
      'progress_chapter': 3,
    },
  };

  http.Response feed(List<Map<String, dynamic>> items) => http.Response(
    jsonEncode({
      'data': items,
      'pagination': {'limit': 1000, 'cursor': 'c1', 'more': false},
    }),
    200,
  );

  /// Serves only active series from the batch, like the live API.
  Future<http.Response> Function(http.Request) server({
    required Set<int> active,
    Map<int, Map<String, dynamic>> single = const {},
    Set<int> unknown = const {},
  }) => (r) async {
    final path = r.url.path;
    if (path.endsWith('/changes')) {
      final ids = {...active, ...single.keys, ...unknown};
      return feed([for (final id in ids) entryItem(id)]);
    }
    if (path.endsWith('/series/batch')) {
      final ids = r.url.queryParametersAll['id']!.map(int.parse);
      return http.Response(
        jsonEncode({
          'data': [
            for (final id in ids)
              if (active.contains(id)) {'id': id, 'title': 'Series $id'},
          ],
        }),
        200,
      );
    }
    final id = int.parse(r.url.pathSegments.last);
    final body = single[id];
    return body == null
        ? http.Response(
            jsonEncode({'status': 404, 'message': 'NOT_FOUND'}),
            404,
          )
        : http.Response(jsonEncode({'status': 200, 'data': body}), 200);
  };

  test(
    'an entry whose series was merged is kept, with the merge noted',
    () async {
      await h.withServer(
        server(
          active: {377},
          single: {
            728: {
              'id': 728,
              'state': 'merged',
              'merged_with': 377,
              'title': 'One Piece (Official Colored)',
            },
          },
        ),
        () => h.service.syncLibrary(),
      );

      expect(await h.entryFor('728'), isNotNull);
      expect(await h.entryFor('377'), isNotNull);
      final row = await (h.db.select(
        h.db.seriesTable,
      )..where((t) => t.id.equals('728'))).getSingle();
      expect(row.state, 'merged');
      expect(row.mergedWith, '377');
    },
  );

  test('the missing series is looked up on its own, from v1', () async {
    await h.withServer(
      server(
        active: {377},
        single: {
          728: {'id': 728, 'state': 'deleted', 'title': 'Gone'},
        },
      ),
      () => h.service.syncLibrary(),
    );

    final single = h.requests.where((r) => r.url.path == '/v1/series/728');
    expect(single, hasLength(1));
    expect(await h.entryFor('728'), isNotNull);
  });

  test('a series that cannot be fetched now flags the library, '
      'without failing the sync', () async {
    final base = server(active: {377}, unknown: {728});
    await h.withServer(
      (r) async => r.url.path == '/v1/series/728'
          ? throw http.ClientException('down')
          : base(r),
      () => h.service.syncLibrary(),
    );

    expect(await h.entryFor('377'), isNotNull);
    expect(h.service.syncStatus.value.error, isNull);
    expect(await h.service.isLibraryIncomplete(), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConstants.libraryCursorKey), 'c1');
  });

  test(
    'a failed re-fetch of a stored series keeps the entry, unflagged',
    () async {
      // No series data version in prefs, so every stored series is re-fetched.
      await h.seedEntry('728');
      final base = server(active: {377}, unknown: {728});
      await h.withServer(
        (r) async => r.url.path == '/v1/series/728'
            ? throw http.ClientException('down')
            : base(r),
        () => h.service.syncLibrary(),
      );

      expect(await h.entryFor('728'), isNotNull);
      expect(await h.service.isLibraryIncomplete(), isFalse);
    },
  );

  test('the flag stays until a full scan fetches the series', () async {
    final base = server(active: {377}, unknown: {728});
    var down = true;
    Future<http.Response> handler(http.Request r) async =>
        down && r.url.path == '/v1/series/728'
        ? throw http.ClientException('down')
        : base(r);

    await h.withServer(handler, () => h.service.syncLibrary());
    down = false;
    // Resumes from the cursor; the feed won't send 728 again.
    await h.withServer(
      (r) async => r.url.path.endsWith('/changes')
          ? http.Response(
              jsonEncode({
                'data': [],
                'pagination': {'limit': 1000, 'cursor': 'c2', 'more': false},
              }),
              200,
            )
          : base(r),
      () => h.service.syncLibrary(),
    );
    expect(await h.service.isLibraryIncomplete(), isTrue);

    await h.withServer(
      (r) async => r.url.path == '/v1/series/728'
          ? http.Response(
              jsonEncode({
                'data': {'id': 728, 'state': 'deleted', 'title': 'Gone'},
              }),
              200,
            )
          : base(r),
      () => h.service.syncLibrary(deep: true),
    );
    expect(await h.service.isLibraryIncomplete(), isFalse);
    expect(await h.entryFor('728'), isNotNull);
  });

  test('a series unknown to the catalog does not fail the sync', () async {
    await h.withServer(
      server(active: {377}, unknown: {999}),
      () => h.service.syncLibrary(),
    );

    expect(await h.entryFor('377'), isNotNull);
    expect(await h.entryFor('999'), isNull);
    expect(h.service.syncStatus.value.error, isNull);
    expect(await h.service.isLibraryIncomplete(), isFalse);
  });
}
