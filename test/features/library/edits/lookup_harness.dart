import 'dart:convert';

import 'package:http/http.dart' as http;

import 'offline_harness.dart';

/// The account as the lookup of one entry shows it: without the dates the feed has.
class LookupHarness extends OfflineHarness {
  final lookups = <String>[];
  http.Response? Function()? lookup;

  @override
  Future<void> setUp() async {
    await super.setUp();
    lookups.clear();
    lookup = null;
  }

  @override
  Future<T> run<T>(Future<T> Function() body) => crud.withServer((r) async {
    final path = r.url.path;
    if (isOffline || r.method != 'GET' || !path.contains('/v1/my/library/')) {
      return forward(r);
    }
    lookups.add(r.url.pathSegments.last);
    final answer = lookup?.call();
    if (answer != null) return answer;
    final entry = server.entries[int.parse(r.url.pathSegments.last)];
    if (entry == null) return http.Response('{}', 404);
    return http.Response(
      jsonEncode({
        'status': 200,
        'data': {...entry}..remove('updated_at'),
      }),
      200,
    );
  }, body);

  Future<void> raise(int chapter) =>
      run(() => library.raiseLibraryEntryProgress('42', chapter: chapter));

  Future<int?> updatedAt() async => (await crud.entryFor('42'))?.updatedAtMs;
}
