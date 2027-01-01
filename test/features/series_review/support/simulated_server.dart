import 'dart:convert';

import '../../../support/fake_backend.dart';
import '../../../support/fake_services.dart';

/// Signed in far enough for the real library service to sync.
class SyncingAuth extends FakeAuth {
  SyncingAuth() : super(signedIn: true);

  @override
  Future<void> ensureLibraryOwner() async {}
}

/// The library endpoints as MangaBaka answers them, down to what it refuses and fills in itself.
class SimulatedServer extends FakeBackend {
  SimulatedServer(Iterable<Map<String, Object?>> series)
    : catalog = {for (final s in series) s['id']! as int: s};

  final Map<int, Map<String, Object?>> catalog;
  final Map<int, Map<String, Object?>> entries = {};
  final List<Map<String, Object?>> _feed = [];

  /// Requests that change something, in order.
  final List<String> writes = [];

  /// Answers a request like 'DELETE /v1/my/library/2' with the status it gives, and does nothing.
  int? Function(String request)? refuse;

  static final String today = DateTime.now().toIso8601String().substring(0, 10);

  /// As if it was added before its series was merged or removed.
  void add(int id, Map<String, Object?> values) => _store(id, {
    'id': id * 10,
    'series_id': id,
    'state': 'reading',
    'is_private': false,
    'priority': 20,
    'list_ids': <int>[],
    'created_at': '2025-01-01T00:00:00.000Z',
    ...values,
  });

  void _store(int id, Map<String, Object?> entry) {
    entries[id] = {...entry, 'updated_at': '2026-12-31T00:00:00.000Z'};
    _feed.add({'type': 'entry', 'action': 'upsert', 'current': entries[id]});
  }

  @override
  (int, Object?) respondTo(String method, Uri uri, List<int> body) {
    final path = uri.path;
    if (refuse?.call('$method $path') case final status?) {
      return (status, {'status': status});
    }
    if (path.endsWith('/my/library/changes')) {
      final from = int.parse(uri.queryParameters['cursor'] ?? '0');
      return (
        200,
        {
          'data': _feed.sublist(from),
          'pagination': {'cursor': '${_feed.length}', 'more': false},
        },
      );
    }
    if (method == 'POST' && path.endsWith('/my/library/batch')) {
      return _batch(
        (jsonDecode(utf8.decode(body)) as List).cast<Map<String, dynamic>>(),
        insertOnly: uri.queryParameters['insert_only'] == 'true',
      );
    }
    if (RegExp(r'/my/library/(\d+)$').firstMatch(path) case final match?
        when method == 'DELETE') {
      return _delete(int.parse(match.group(1)!));
    }
    if (path.endsWith('/series/batch')) {
      return (
        200,
        {
          'data': [
            for (final id in uri.queryParametersAll['id'] ?? const <String>[])
              if (catalog[int.parse(id)] case final series?
                  when series['state'] == 'active')
                series,
          ],
        },
      );
    }
    if (RegExp(r'/series/(\d+)$').firstMatch(path) case final match?) {
      final series = catalog[int.parse(match.group(1)!)];
      return series == null ? (404, {'status': 404}) : (200, {'data': series});
    }
    return super.respondTo(method, uri, body);
  }

  /// All of it or nothing, and never for a series that is merged or removed.
  (int, Object?) _batch(
    List<Map<String, dynamic>> sent, {
    required bool insertOnly,
  }) {
    final ids = [for (final e in sent) e['series_id'] as int];
    writes.add('batch ${ids.join(',')}');
    if (ids.any((id) => catalog[id]?['state'] != 'active')) {
      return (400, {'status': 400, 'message': 'Series not active'});
    }
    for (final values in sent) {
      final id = values['series_id'] as int;
      final old = entries[id];
      if (insertOnly && old != null) continue;
      final next = <String, Object?>{
        'id': id * 10,
        'is_private': false,
        'priority': 20,
        'list_ids': <int>[],
        'created_at': '${today}T00:00:00.000Z',
        ...?old,
        ...values,
      };
      if (next.remove('lists') case final lists?) next['list_ids'] = lists;
      if (values['state'] case final state? when state != old?['state']) {
        if (state == 'reading') next['start_date'] ??= today;
        if (state == 'completed') next['finish_date'] ??= today;
      }
      _store(id, next);
    }
    return (200, {'status': 200, 'data': <Object?>[]});
  }

  (int, Object?) _delete(int id) {
    writes.add('delete $id');
    final entry = entries.remove(id);
    if (entry == null) return (404, {'status': 404});
    _feed.add({'type': 'entry', 'action': 'delete', 'current': entry});
    return (200, {'status': 200});
  }
}
