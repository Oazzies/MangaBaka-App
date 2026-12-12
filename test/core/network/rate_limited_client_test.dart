import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/network/api_rate_limiter.dart';
import 'package:mangabaka_app/core/network/rate_limited_client.dart';

import '../../support/fake_time.dart';

class _GetOnly extends Fake implements http.Client {
  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async =>
      http.Response('ok', 200);
}

void main() {
  late FakeTime time;
  late List<Duration> sent;

  setUp(() {
    time = FakeTime();
    sent = [];
    ApiRateLimiter.shared = ApiRateLimiter(now: time.clock, delay: time.delay);
  });

  tearDown(() => ApiRateLimiter.shared = ApiRateLimiter.unlimited());

  final url = Uri.parse('https://api.mangabaka.org/v1/series/1');

  RateLimitedClient clientAnswering(http.Response Function() answer) =>
      RateLimitedClient(
        MockClient((_) async {
          sent.add(time.now);
          return answer();
        }),
      );

  test('sends every request through the shared limiter', () async {
    final client = clientAnswering(() => http.Response('{}', 200));
    for (var i = 0; i < 6; i++) {
      client.get(url);
    }
    await time.advance(const Duration(seconds: 2));

    expect(sent, hasLength(6));
    expect(sent.last, ApiRateLimiter.interval * 2);
  });

  test('a 429 holds the next request for its Retry-After', () async {
    var status = 429;
    final client = clientAnswering(
      () => http.Response('', status, headers: {'retry-after': '3'}),
    );
    client.get(url);
    await time.advance(const Duration(milliseconds: 50));
    status = 200;

    client.get(url);
    await time.advance(const Duration(seconds: 4));

    expect(sent, hasLength(2));
    expect(sent.last, greaterThanOrEqualTo(const Duration(seconds: 3)));
  });

  test('a 429 without Retry-After holds for the documented 10s', () async {
    var status = 429;
    final client = clientAnswering(() => http.Response('', status));
    client.get(url);
    await time.advance(const Duration(milliseconds: 50));
    status = 200;

    client.get(url);
    await time.advance(const Duration(seconds: 11));

    expect(sent.last, greaterThanOrEqualTo(ApiRateLimiter.defaultRetryAfter));
  });

  test('hands each verb to the same verb of the inner client', () async {
    final response = await RateLimitedClient(_GetOnly()).get(url);
    expect(response.body, 'ok');
  });
}
