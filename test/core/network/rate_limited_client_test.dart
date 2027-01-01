import 'dart:math';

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

  group('an answer from the CDN cache', () {
    const cached = {'cf-cache-status': 'HIT'};
    const signedIn = {'authorization': 'Bearer token'};

    Future<List<Duration>> sendTen(
      Map<String, String> answer, {
      Map<String, String>? headers,
    }) async {
      final client = clientAnswering(
        () => http.Response('{}', 200, headers: answer),
      );
      sent.clear();
      final start = time.now;
      for (var i = 0; i < 10; i++) {
        client.get(url, headers: headers);
      }
      await time.advance(const Duration(seconds: 5));
      return [for (final at in sent) at - start];
    }

    final paced = ApiRateLimiter.interval * (10 - ApiRateLimiter.burst);

    test('frees its slot for the next request', () async {
      expect(await sendTen(cached), List.filled(10, Duration.zero));
    });

    for (final status in ['MISS', 'EXPIRED', 'STALE', 'DYNAMIC']) {
      test('is not one marked $status', () async {
        expect((await sendTen({'cf-cache-status': status})).last, paced);
      });
    }

    test('keeps its slot when the request was signed in', () async {
      expect((await sendTen(cached, headers: signedIn)).last, paced);
    });

    test('keeps its slot for a while after any 429', () async {
      final refusing = clientAnswering(() => http.Response('', 429));
      refusing.get(Uri.parse('https://api.mangabaka.org/v2/series/search'));
      await time.advance(ApiRateLimiter.defaultRetryAfter);

      expect((await sendTen(cached)).last, paced);

      await time.advance(
        ApiRateLimiter.countAllAfter429,
        step: const Duration(seconds: 1),
      );
      expect(await sendTen(cached), List.filled(10, Duration.zero));
    });
  });

  for (final (answer, sends) in const [
    (200, [0, 0, 0, 200, 550, 900]),
    (500, [0, 0, 0, 350, 700, 1050]),
  ]) {
    test('a cached answer after $answer ms frees only what is left', () async {
      final client = RateLimitedClient(
        MockClient((request) async {
          if (request.url.query != 'hit') {
            sent.add(time.now);
            return http.Response('{}', 200);
          }
          await time.delay(Duration(milliseconds: answer));
          return http.Response('{}', 200, headers: {'cf-cache-status': 'HIT'});
        }),
      );
      client.get(url.replace(query: 'hit'));
      for (var i = 0; i < 6; i++) {
        client.get(url);
      }
      await time.advance(const Duration(seconds: 2));

      expect([for (final at in sent) at.inMilliseconds], sends);
    });
  }

  test('no mix of answers and waits goes over the limit', () async {
    const step = Duration(milliseconds: 150);
    for (var seed = 0; seed < 8; seed++) {
      final random = Random(seed);
      var full = time.now;
      var refused = 0;
      final client = RateLimitedClient(
        MockClient((request) async {
          final hit = request.url.query == 'hit';
          if (!hit) {
            full =
                (full > time.now ? full : time.now) + ApiRateLimiter.interval;
            final limit = ApiRateLimiter.interval * ApiRateLimiter.burst;
            if (full > time.now + limit) refused++;
          }
          await time.delay(Duration(milliseconds: random.nextInt(1500)));
          return http.Response(
            '{}',
            200,
            headers: {'cf-cache-status': hit ? 'HIT' : 'MISS'},
          );
        }),
      );
      for (var wave = 0; wave < 8; wave++) {
        final kind = random.nextBool() ? 'hit' : 'miss';
        for (var i = 0; i < 4; i++) {
          client.get(url.replace(query: kind));
        }
        client.get(url.replace(query: random.nextBool() ? 'hit' : 'miss'));
        await time.advance(step * random.nextInt(12), step: step);
      }
      await time.advance(const Duration(seconds: 15), step: step);

      expect(refused, 0, reason: 'seed $seed');
    }
  });

  test('hands each verb to the same verb of the inner client', () async {
    final response = await RateLimitedClient(_GetOnly()).get(url);
    expect(response.body, 'ok');
  });
}
