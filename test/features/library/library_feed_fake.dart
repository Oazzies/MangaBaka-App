import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// A library on the server. A page of the feed holds it as it was when asked for, and arrives once
/// [page] completes; a write lands once [arrival] completes, and is answered once [answer] does.
class LibraryFeedFake {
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
}
