import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// Ids missing from the answer could not be looked up this time; null means no cover.
typedef SeriesBatchFetch =
    Future<Map<String, Series?>> Function(List<String> ids);
typedef CoverTimerFactory =
    Timer Function(Duration delay, void Function() callback);

/// Covers for on-screen series: one batch per visible set, [gap] apart, each id answered once.
/// A failed lookup is asked again while still on screen, waiting twice as long each time.
class SeriesCoverQueue extends ChangeNotifier {
  SeriesCoverQueue({
    required SeriesBatchFetch fetch,
    this.settle = const Duration(milliseconds: 300),
    this.gap = const Duration(seconds: 3),
    this.batchSize = 50,
    this.maxBackoff = const Duration(minutes: 1),
    DateTime Function()? now,
    CoverTimerFactory? timer,
  }) : _fetch = fetch,
       _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new;

  static final _logger = LoggingService.logger;

  /// A card that scrolls straight past is gone before this elapses, and costs nothing.
  final Duration settle;
  final Duration gap;
  final int batchSize;
  final Duration maxBackoff;

  final SeriesBatchFetch _fetch;
  final DateTime Function() _now;
  final CoverTimerFactory _timer;

  final Map<String, String?> _resolved = {};
  final Map<String, int> _visible = {};
  final Set<String> _inFlight = {};
  Timer? _pending;
  DateTime? _lastSent;
  int _failures = 0;
  bool _disposed = false;

  /// Null until resolved, and after a lookup that found no cover.
  String? coverFor(String id) => _resolved[id];

  void show(String id) {
    if (_resolved.containsKey(id)) return;
    _visible[id] = (_visible[id] ?? 0) + 1;
    _schedule();
  }

  void hide(String id) {
    final count = _visible[id];
    if (count == null) return;
    if (count <= 1) {
      _visible.remove(id);
    } else {
      _visible[id] = count - 1;
    }
  }

  Iterable<String> get _wanted => _visible.keys.where(
    (id) => !_resolved.containsKey(id) && !_inFlight.contains(id),
  );

  void _schedule() {
    if (_disposed || _pending != null || _inFlight.isNotEmpty) return;
    if (_wanted.isEmpty) return;
    var wait = settle;
    final last = _lastSent;
    if (last != null) {
      final untilGap = _backoff - _now().difference(last);
      if (untilGap > wait) wait = untilGap;
    }
    _pending = _timer(wait, _send);
  }

  Duration get _backoff {
    if (_failures == 0) return gap;
    final grown = gap * (1 << _failures.clamp(1, 16));
    return grown < maxBackoff ? grown : maxBackoff;
  }

  Future<void> _send() async {
    _pending = null;
    if (_disposed) return;
    final batch = _wanted.take(batchSize).toList();
    if (batch.isEmpty) return;
    _inFlight.addAll(batch);
    _lastSent = _now();

    var answered = const <String, Series?>{};
    try {
      answered = await _fetch(batch);
    } catch (e) {
      _logger.fine('Cover lookup for ${batch.length} series failed: $e');
    }
    if (_disposed) return;
    _inFlight.clear();
    for (final id in batch) {
      if (!answered.containsKey(id)) continue;
      final url = answered[id]?.coverUrl ?? '';
      _resolved[id] = url.isEmpty ? null : url;
      _visible.remove(id);
    }
    _failures = batch.every(answered.containsKey) ? 0 : _failures + 1;
    notifyListeners();
    _schedule();
  }

  @override
  void dispose() {
    _disposed = true;
    _pending?.cancel();
    _pending = null;
    super.dispose();
  }
}
