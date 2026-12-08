import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';

void main() {
  late List<http.Request> requests;
  late List<Duration> pauses;
  late SeriesLookup last;

  setUp(() {
    requests = [];
    pauses = [];
  });

  LibrarySeriesClient client() => LibrarySeriesClient(
    logger: Logger('test'),
    pause: (d) async => pauses.add(d),
  );

  http.Response ok(Object data) =>
      http.Response(jsonEncode({'status': 200, 'data': data}), 200);

  Map<String, Object?> series(String id, {String state = 'active'}) => {
    'id': int.parse(id),
    'state': state,
    'title': 'Series $id',
  };

  /// A catalog where [active] come back from the batch and [single] only on their own.
  Future<List<String>> fetch(
    List<String> ids, {
    Set<String> active = const {},
    Map<String, Map<String, Object?>> single = const {},
    Future<http.Response?> Function(http.Request)? override,
  }) => http.runWithClient(
    () async {
      last = await client().fetch(ids);
      return [for (final s in last.series) s.id];
    },
    () => MockClient((r) async {
      requests.add(r);
      final custom = await override?.call(r);
      if (custom != null) return custom;
      if (r.url.path == '/v1/series/batch') {
        return ok([
          for (final id in r.url.queryParametersAll['id']!)
            if (active.contains(id)) series(id),
        ]);
      }
      final body = single[r.url.pathSegments.last];
      return body == null
          ? http.Response(jsonEncode({'status': 404}), 404)
          : ok(body);
    }),
  );

  test('asks the batch for up to 50 ids at a time, spaced out', () async {
    final ids = [for (var i = 1; i <= 120; i++) '$i'];

    final found = await fetch(ids, active: ids.toSet());

    expect(found, ids);
    expect(requests.map((r) => r.url.queryParametersAll['id']!.length), [
      50,
      50,
      20,
    ]);
    expect(pauses, [LibrarySeriesClient.spacing, LibrarySeriesClient.spacing]);
  });

  test('looks up on its own each series the batch leaves out', () async {
    final found = await fetch(
      ['1', '2'],
      active: {'1'},
      single: {'2': series('2', state: 'merged')},
    );

    expect(found, ['1', '2']);
    expect(requests.last.url.path, '/v1/series/2');
  });

  test('a series unknown to the catalog is left out, not failed', () async {
    expect(await fetch(['1', '2'], active: {'1'}), ['1']);
    expect(last.failed, isEmpty);
  });

  test('single lookups are spaced out like batches', () async {
    await fetch(['1', '2', '3'], active: {'1'});

    expect(requests, hasLength(3));
    expect(pauses, [LibrarySeriesClient.spacing, LibrarySeriesClient.spacing]);
  });

  group('a lookup that fails is reported, not thrown', () {
    Future<void> expectFailed(
      Future<http.Response?> Function(http.Request) single,
    ) async {
      final found = await fetch(
        ['1', '2'],
        active: {'1'},
        override: (r) async =>
            r.url.path == '/v1/series/2' ? await single(r) : null,
      );
      expect(found, ['1']);
      expect(last.failed, {'2'});
    }

    test('on a network error', () async {
      await expectFailed((_) async => throw http.ClientException('down'));
    });

    test('on a 5xx that outlasts the retries', () async {
      await expectFailed((_) async => http.Response('', 503));
    });

    test('on a body that is not JSON', () async {
      await expectFailed((_) async => http.Response('<html>', 200));
    });

    test('on a status other than 404', () async {
      await expectFailed((_) async => http.Response('', 403));
    });

    test('on a 200 whose data is not a series', () async {
      await expectFailed((_) async => ok([]));
    });
  });

  test('stops between requests once the caller is outdated', () async {
    final lookup = await http.runWithClient(
      () => client().fetch(['1', '2', '3'], isStale: () => requests.isNotEmpty),
      () => MockClient((r) async {
        requests.add(r);
        return ok([series('1')]);
      }),
    );

    expect(requests, hasLength(1));
    expect([for (final s in lookup.series) s.id], ['1']);
  });

  test('a batch whose body is not JSON fails its ids, alone', () async {
    final found = await fetch(
      ['1', '2'],
      active: {'1', '2'},
      override: (r) async => http.Response('<html>', 200),
    );

    expect(found, isEmpty);
    expect(last.failed, {'1', '2'});
    expect(requests, hasLength(1));
  });

  test('a 429 waits as long as Retry-After says, then retries', () async {
    var limited = false;
    final found = await fetch(
      ['1'],
      active: {'1'},
      override: (r) async {
        if (limited) return null;
        limited = true;
        return http.Response('', 429, headers: {'retry-after': '7'});
      },
    );

    expect(found, ['1']);
    expect(pauses, [const Duration(seconds: 7)]);
  });

  test('one lookup shares a single http client', () async {
    var clients = 0;
    await http.runWithClient(
      () => client().fetch(['1', '2']),
      () {
        clients++;
        return MockClient(
          (r) async => r.url.path == '/v1/series/batch'
              ? ok([series('1')])
              : ok(series('2')),
        );
      },
    );
    expect(clients, 1);
  });
}
