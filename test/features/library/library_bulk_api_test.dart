import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_api.dart';

import '../../support/fake_services.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;
  late LibraryBulkApi api;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    requests = [];
    handler = (_) => json({
      'status': 200,
      'data': {'updated': 1, 'skipped': 0},
    });
    final auth = FakeAuth(signedIn: true);
    api = LibraryBulkApi(
      auth: () => auth,
      client: MockClient((r) async {
        requests.add(r);
        return handler(r);
      }),
    );
  });

  tearDown(resetServiceLocator);

  Map<String, dynamic> body(int i) =>
      jsonDecode(requests[i].body) as Map<String, dynamic>;

  group('change bodies', () {
    test('set_state sends set_progress only for completed with a fill', () {
      expect(const BulkSetState('reading', fillChapters: true).toJson(), {
        'action': 'set_state',
        'state': 'reading',
      });
      expect(const BulkSetState('completed').toJson(), {
        'action': 'set_state',
        'state': 'completed',
      });
      expect(const BulkSetState('completed', fillVolumes: true).toJson(), {
        'action': 'set_state',
        'state': 'completed',
        'set_progress': {'chapter': false, 'volume': true},
      });
    });

    test('lists, visibility and delete', () {
      expect(const BulkUpdateLists(add: [1], remove: [2, 3]).toJson(), {
        'action': 'update_lists',
        'add': [1],
        'remove': [2, 3],
      });
      expect(const BulkSetVisibility(isPrivate: true).toJson(), {
        'action': 'set_visibility',
        'is_private': true,
      });
      expect(const BulkDelete().toJson(), {'action': 'delete'});
    });
  });

  test('ids go out as series_ids', () async {
    await api.sendIds([1, 2], const BulkDelete());
    expect(requests.single.method, 'POST');
    expect(requests.single.url.path, '/v2/my/library/bulk');
    expect(body(0), {
      'target': {
        'series_ids': [1, 2],
      },
      'change': {'action': 'delete'},
    });
  });

  test('more than 100 ids is refused before any request', () async {
    expect(
      () => api.sendIds(List.generate(101, (i) => i + 1), const BulkDelete()),
      throwsArgumentError,
    );
    expect(requests, isEmpty);
  });

  test('a filter target always carries expected_count', () async {
    const filter = LibraryBulkFilter(
      state: ['reading'],
      contentRating: ['safe'],
      lists: [7],
    );
    await api.sendFilter(filter, 42, const BulkSetVisibility(isPrivate: false));
    expect(body(0)['target'], {
      'filter': {
        'content_rating': ['safe'],
        'state': ['reading'],
        'list': ['7'],
      },
      'expected_count': 42,
    });
  });

  test('summary sends repeated params and reads matched', () async {
    handler = (_) => json({
      'status': 200,
      'data': {
        'matched': 12,
        'lists': [
          {'id': 7, 'series_count': 3},
          {'id': 9, 'series_count': 12},
        ],
      },
    });
    final summary = await api.summary(
      const LibraryBulkFilter(type: ['manga', 'manhwa'], state: ['paused']),
    );
    expect(summary.matched, 12);
    expect(summary.lists, {7: 3, 9: 12});
    final url = requests.single.url;
    expect(requests.single.method, 'GET');
    expect(url.path, '/v2/my/library/bulk/summary');
    expect(url.queryParametersAll['type'], ['manga', 'manhwa']);
    expect(url.queryParametersAll['state'], ['paused']);
  });

  test('a summary without a count or lists is a parse failure', () async {
    for (final data in [
      <Object>[],
      {'matched': 3},
      {
        'matched': 3,
        'lists': [
          {'id': 7},
        ],
      },
    ]) {
      handler = (_) => json({'status': 200, 'data': data});
      await expectLater(
        api.summary(const LibraryBulkFilter()),
        throwsA(isA<ParseException>()),
      );
    }
  });

  test('a 409 carries the library_changed code', () async {
    handler = (_) =>
        json({'status': 409, 'code': 'library_changed', 'message': 'x'}, 409);
    await expectLater(
      api.sendFilter(const LibraryBulkFilter(), 3, const BulkSetState('read')),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 409)
            .having((e) => e.code, 'code', LibraryBulkApi.libraryChanged),
      ),
    );
  });

  testWidgets('a write waits past the usual request timeout', (tester) async {
    final auth = FakeAuth(signedIn: true);
    final slow = LibraryBulkApi(
      auth: () => auth,
      client: MockClient((r) async {
        await Future<void>.delayed(const Duration(seconds: 45));
        return json({
          'status': 200,
          'data': {'updated': 1, 'skipped': 0},
        });
      }),
    );
    Object? outcome;
    slow
        .sendIds([1], const BulkSetState('paused'))
        .then<void>(
          (_) => outcome = 'done',
          onError: (Object e) => outcome = e,
        );
    await tester.pump(const Duration(seconds: 46));
    expect(outcome, 'done');
  });
}
