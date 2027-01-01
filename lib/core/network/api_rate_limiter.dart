import 'dart:async';
import 'dart:collection';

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
  static const Duration countAllAfter429 = Duration(minutes: 5);

  static final String _host = Uri.parse(AppConstants.baseApiUrl).host;

  final bool _enabled;
  final Duration Function() _now;
  final Future<void> Function(Duration) _delay;

  late final _Bucket _general = _Bucket(interval, _now, _delay);
  late final _Bucket _search = _Bucket(searchInterval, _now, _delay);
  Duration _countAllUntil = Duration.zero;

  /// Null for a request that isn't paced.
  Future<RateSlot?> acquire(Uri url) async => _bucketFor(url)?.take();

  /// For an answer the server never counted. Ignored for a while after a 429, so that a server
  /// that does count it can't refuse one request after another.
  void giveBack(RateSlot slot) {
    if (_now() >= _countAllUntil) slot._bucket.giveBack(slot);
  }

  /// Holds [url]'s bucket for [wait]; queued callers are paced again once it ends.
  void backOff(Uri url, Duration wait) {
    final bucket = _bucketFor(url);
    if (bucket == null) return;
    _countAllUntil = _now() + countAllAfter429;
    bucket.block(_now() + wait);
  }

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

/// The part of the budget one request used.
class RateSlot {
  RateSlot._(this._bucket, this._refilledAt);

  final _Bucket _bucket;
  Duration _refilledAt;
}

/// A token bucket kept as the moment it is full again (GCRA). Slots refill one after another.
class _Bucket {
  _Bucket(this._interval, this._now, this._delay);

  final Duration _interval;
  final Duration Function() _now;
  final Future<void> Function(Duration) _delay;

  final Queue<Completer<RateSlot>> _waiting = Queue();
  List<RateSlot> _refilling = [];
  Duration _fullAt = Duration.zero;
  Duration _blockedUntil = Duration.zero;
  Duration? _wakeAt;

  Future<RateSlot> take() {
    final turn = Completer<RateSlot>();
    _waiting.add(turn);
    _serve();
    return turn.future;
  }

  void giveBack(RateSlot slot) {
    final left = slot._refilledAt - _now();
    final index = _refilling.indexOf(slot);
    // Time already gave it back. Counting it twice would let through more than the server takes.
    if (index < 0 || left <= Duration.zero) return;
    final gain = left < _interval ? left : _interval;
    for (final later in _refilling.skip(index + 1)) {
      later._refilledAt -= gain;
    }
    _refilling.removeAt(index);
    _fullAt -= gain;
    _serve();
  }

  void block(Duration until) {
    if (until > _blockedUntil) _blockedUntil = until;
    if (until > _fullAt) _fullAt = until;
  }

  void _serve() {
    while (_waiting.isNotEmpty) {
      final now = _now();
      final free = _fullAt - _interval * (ApiRateLimiter.burst - 1);
      final at = free > _blockedUntil ? free : _blockedUntil;
      if (at > now) return _serveAt(at, now);
      _fullAt = (_fullAt > now ? _fullAt : now) + _interval;
      final slot = RateSlot._(this, _fullAt);
      _refilling = [
        for (final used in _refilling)
          if (used._refilledAt > now) used,
        slot,
      ];
      _waiting.removeFirst().complete(slot);
    }
  }

  void _serveAt(Duration at, Duration now) {
    final planned = _wakeAt;
    if (planned != null && planned <= at) return;
    _wakeAt = at;
    _delay(at - now).then((_) {
      if (_wakeAt == at) _wakeAt = null;
      _serve();
    });
  }
}
