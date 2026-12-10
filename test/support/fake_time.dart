import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// A manual clock for code that takes a `now` and a `delay`, so no real Timer is ever started.
class FakeTime {
  Duration now = Duration.zero;
  final List<(Duration, Completer<void>)> _sleepers = [];

  Duration clock() => now;

  Future<void> delay(Duration d) {
    final done = Completer<void>();
    _sleepers.add((now + d, done));
    return done.future;
  }

  Future<void> advance(
    Duration by, {
    Duration step = const Duration(milliseconds: 50),
  }) async {
    final end = now + by;
    await pumpEventQueue();
    while (now < end) {
      now += step;
      for (final sleeper in [..._sleepers]) {
        if (sleeper.$1 > now) continue;
        _sleepers.remove(sleeper);
        sleeper.$2.complete();
      }
      await pumpEventQueue();
    }
  }
}
