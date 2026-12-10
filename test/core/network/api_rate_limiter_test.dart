import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/network/api_rate_limiter.dart';

import '../../support/fake_time.dart';

void main() {
  late FakeTime time;
  late ApiRateLimiter limiter;
  late List<Duration> sent;

  setUp(() {
    time = FakeTime();
    limiter = ApiRateLimiter(now: time.clock, delay: time.delay);
    sent = [];
  });

  final library = Uri.parse('https://api.mangabaka.org/v1/my/library');
  final search = Uri.parse('https://api.mangabaka.org/v2/series/search?q=a');
  const ms = Duration(milliseconds: 1);
  const burst = ApiRateLimiter.burst;
  const gap = ApiRateLimiter.interval;

  void fire(Uri url, int count) {
    for (var i = 0; i < count; i++) {
      limiter.acquire(url).then((_) => sent.add(time.now));
    }
  }

  List<Duration> paced(
    int count,
    Duration step, {
    Duration from = Duration.zero,
  }) => [
    for (var i = 0; i < count; i++)
      i < burst ? from : from + step * (i - burst + 1),
  ];

  test('lets a burst through at once, then paces the rest', () async {
    fire(library, 10);
    await time.advance(const Duration(seconds: 5));

    expect(sent, paced(10, gap));
  });

  test('no minute ever sees more than the server limit of 180', () async {
    fire(library, 400);
    await time.advance(const Duration(minutes: 2), step: gap ~/ 2);

    for (final start in sent) {
      final end = start + const Duration(minutes: 1);
      final inWindow = sent.where((t) => t >= start && t < end);
      expect(inWindow.length, lessThanOrEqualTo(180));
    }
  });

  test('paces search on its own, tighter bucket', () async {
    fire(search, 6);
    fire(library, 2);
    await time.advance(const Duration(seconds: 6));

    expect(sent.take(burst + 2), everyElement(Duration.zero));
    expect(sent.skip(burst + 2), [
      ApiRateLimiter.searchInterval,
      ApiRateLimiter.searchInterval * 2,
    ]);
  });

  test('never holds back a host other than the API', () async {
    fire(Uri.parse('https://mangabaka.org/auth/oauth2/token'), 20);
    fire(Uri.parse('https://graphql.anilist.co'), 20);
    await time.advance(gap);

    expect(sent, List.filled(40, Duration.zero));
  });

  test('a quiet spell refills the burst', () async {
    fire(library, burst);
    await time.advance(gap * burst);
    sent.clear();

    fire(library, burst);
    await time.advance(gap);

    expect(sent, List.filled(burst, gap * burst));
  });

  test('a 429 holds every request for Retry-After, then paces again', () async {
    fire(library, 8);
    await time.advance(gap);
    final before = sent.length;

    limiter.backOff(library, const Duration(seconds: 10));
    await time.advance(const Duration(seconds: 13));

    final after = sent.skip(before).toList();
    expect(after, hasLength(8 - before));
    expect(
      after.first,
      greaterThanOrEqualTo(gap + const Duration(seconds: 10)),
    );
    final atOnce = after.where((t) => t == after.first).length;
    expect(atOnce, lessThanOrEqualTo(burst));
  });

  test('a request made during a back-off waits it out', () async {
    limiter.backOff(library, const Duration(seconds: 10));
    fire(library, 1);
    await time.advance(const Duration(seconds: 11));

    expect(sent.single, greaterThanOrEqualTo(const Duration(seconds: 10)));
    expect(sent.single, lessThan(const Duration(seconds: 10) + ms * 50));
  });

  test('a search 429 leaves other requests alone', () async {
    limiter.backOff(search, const Duration(seconds: 10));
    fire(library, 1);
    await time.advance(gap);

    expect(sent, [Duration.zero]);
  });

  test('unlimited never waits', () async {
    final open = ApiRateLimiter.unlimited();
    final clock = Stopwatch()..start();
    open.backOff(library, const Duration(seconds: 10));
    for (var i = 0; i < 50; i++) {
      await open.acquire(library);
    }

    expect(clock.elapsed, lessThan(const Duration(seconds: 1)));
  });
}
