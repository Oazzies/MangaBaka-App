import 'package:mangabaka_app/core/constants/app_constants.dart';

/// Paces every request to the MangaBaka API under its per-IP limits: search 30 a minute,
/// everything else 180 a minute, each with a server burst of 5.
class ApiRateLimiter {
  ApiRateLimiter({
    Duration Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _enabled = true,
       _now = now ?? _stopwatch(),
       _delay = delay ?? Future<void>.delayed;

  ApiRateLimiter.unlimited()
    : _enabled = false,
      _now = _zero,
      _delay = Future<void>.delayed;

  static ApiRateLimiter shared = ApiRateLimiter();

  // One under the server's burst and a little under its rate, so network jitter can't trip it.
  static const int burst = 4;
  static const Duration interval = Duration(milliseconds: 350);
  static const Duration searchInterval = Duration(milliseconds: 2100);
  static const Duration defaultRetryAfter = Duration(seconds: 10);

  static final String _host = Uri.parse(AppConstants.baseApiUrl).host;

  final bool _enabled;
  final Duration Function() _now;
  final Future<void> Function(Duration) _delay;

  late final _Bucket _general = _Bucket(interval);
  late final _Bucket _search = _Bucket(searchInterval);

  Future<void> acquire(Uri url) async {
    final bucket = _bucketFor(url);
    if (bucket == null) return;
    while (true) {
      final epoch = bucket.epoch;
      final now = _now();
      final at = bucket.reserve(now);
      if (at <= now) return;
      await _delay(at - now);
      if (bucket.epoch == epoch) return;
    }
  }

  /// Holds [url]'s bucket for [wait]; queued callers are paced again once it ends.
  void backOff(Uri url, Duration wait) => _bucketFor(url)?.block(_now() + wait);

  _Bucket? _bucketFor(Uri url) {
    if (!_enabled || url.host != _host) return null;
    final segments = url.pathSegments;
    final isSearch =
        segments.length >= 3 &&
        segments[1] == 'series' &&
        segments[2] == 'search';
    return isSearch ? _search : _general;
  }

  static Duration _zero() => Duration.zero;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}

/// A token bucket kept as its next free slot (GCRA), so a reservation is one comparison.
class _Bucket {
  _Bucket(this.interval);

  final Duration interval;
  Duration get _tolerance => interval * (ApiRateLimiter.burst - 1);

  Duration _next = Duration.zero;
  Duration _blockedUntil = Duration.zero;
  int epoch = 0;

  Duration reserve(Duration now) {
    var at = now;
    if (_blockedUntil > at) at = _blockedUntil;
    final earliest = _next - _tolerance;
    if (earliest > at) at = earliest;
    _next = (_next > at ? _next : at) + interval;
    return at;
  }

  void block(Duration until) {
    if (until <= _blockedUntil) return;
    _blockedUntil = until;
    // Every sleeper wakes, sees the new epoch and reserves again, so the old plan is dropped.
    _next = until;
    epoch++;
  }
}
