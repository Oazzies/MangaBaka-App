import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();
  final url = Uri.parse('https://api.example/v2/my/thing');

  setUp(h.setUp);
  tearDown(h.tearDown);

  AuthorizedApi api(
    Future<http.Response> Function(http.Request) handler, {
    List<Duration>? waits,
  }) => AuthorizedApi(
    auth: () => h.auth,
    client: MockClient((r) async {
      h.requests.add(r);
      return handler(r);
    }),
    delay: (d) async => waits?.add(d),
  );

  test('a 429 waits out Retry-After, then retries', () async {
    final waits = <Duration>[];
    final response = await api(
      (_) async => h.requests.length == 1
          ? http.Response('', 429, headers: {'retry-after': '3'})
          : http.Response('{}', 200),
      waits: waits,
    ).send('thing', (c, headers) => c.get(url, headers: headers));

    expect(response.statusCode, 200);
    expect(waits, [const Duration(seconds: 3)]);
    expect(h.requests, hasLength(2));
  });

  test('a 429 that persists comes back to the caller', () async {
    final response = await api(
      (_) async => http.Response('', 429, headers: {'retry-after': '1'}),
    ).send('thing', (c, headers) => c.get(url, headers: headers));

    expect(response.statusCode, 429);
    expect(h.requests, hasLength(3));
  });

  testWidgets('a request gives up at its own timeout', (tester) async {
    final never = Completer<http.Response>();
    Object? failure;
    api((_) => never.future)
        .send(
          'thing',
          (c, headers) => c.get(url, headers: headers),
          timeout: const Duration(minutes: 2),
        )
        .catchError((Object e) {
          failure = e;
          return http.Response('', 599);
        });
    await tester.pump(const Duration(seconds: 90));
    expect(failure, isNull);
    await tester.pump(const Duration(seconds: 31));
    expect(failure, isA<NetworkException>());
  });

  test('sends the bearer token and a JSON content type', () async {
    await api(
      (_) async => http.Response('{}', 200),
    ).send('thing', (c, headers) => c.post(url, headers: headers));

    final sent = h.requests.single.headers;
    expect(sent['Authorization'], startsWith('Bearer '));
    expect(sent['Content-Type'], startsWith('application/json'));
  });

  test('a dropped connection becomes a NetworkException', () async {
    await expectLater(
      api(
        (_) async => throw http.ClientException('reset'),
      ).send('thing', (c, headers) => c.get(url, headers: headers)),
      throwsA(
        isA<NetworkException>().having((e) => e.code, 'code', 'NETWORK_ERROR'),
      ),
    );
  });

  test('a timeout becomes a NetworkException', () async {
    await expectLater(
      api(
        (_) async => throw TimeoutException('slow'),
      ).send('thing', (c, headers) => c.get(url, headers: headers)),
      throwsA(isA<NetworkException>().having((e) => e.code, 'code', 'TIMEOUT')),
    );
  });
}
