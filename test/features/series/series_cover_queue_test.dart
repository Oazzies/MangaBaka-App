import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_cover_queue.dart';

import '../../support/fixtures.dart';

class _FakeTimer implements Timer {
  _FakeTimer(this.delay, this.callback);

  final Duration delay;
  final void Function() callback;
  bool cancelled = false;

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled;

  @override
  int get tick => 0;
}

class _Harness {
  DateTime now = DateTime(2026, 12, 8, 12);
  final timers = <_FakeTimer>[];
  final requests = <List<String>>[];
  final Set<String> offline = {};
  final Set<String> unanswered = {};
  late final SeriesCoverQueue queue = SeriesCoverQueue(
    fetch: (ids) async {
      requests.add(ids);
      if (ids.any(offline.contains)) throw Exception('offline');
      return {
        for (final id in ids)
          if (!unanswered.contains(id)) id: _series(id),
      };
    },
    now: () => now,
    timer: (delay, callback) {
      final t = _FakeTimer(delay, callback);
      timers.add(t);
      return t;
    },
  );

  _FakeTimer get pending => timers.lastWhere((t) => !t.cancelled);

  Future<void> fire() async {
    final t = pending..cancelled = true;
    t.callback();
    await pumpEventQueue();
  }
}

Series _series(String id) => Series.fromSimilarJson({
  ...Fixtures.seriesJson(0),
  'id': id,
  'cover': {'x350': 'https://cdn.example/$id.jpg'},
});

void main() {
  late _Harness h;

  setUp(() => h = _Harness());
  tearDown(() => h.queue.dispose());

  test('only ids still on screen when the batch leaves are fetched', () async {
    h.queue
      ..show('1')
      ..show('2')
      ..show('3')
      ..hide('2');

    await h.fire();

    expect(h.requests, [
      ['1', '3'],
    ]);
    expect(h.queue.coverFor('1'), 'https://cdn.example/1.jpg');
    expect(h.queue.coverFor('2'), isNull);
  });

  test('an id visible twice is asked for once', () async {
    h.queue
      ..show('1')
      ..show('1');
    await h.fire();
    h.queue.show('1');

    expect(h.requests, [
      ['1'],
    ]);
    expect(h.timers.where((t) => !t.cancelled), isEmpty);
  });

  test('requests are spaced by the gap', () async {
    h.queue.show('1');
    expect(h.pending.delay, h.queue.settle);
    await h.fire();

    h.now = h.now.add(const Duration(seconds: 1));
    h.queue.show('2');

    expect(h.pending.delay, h.queue.gap - const Duration(seconds: 1));
  });

  test('a failed batch is asked again, waiting longer each time', () async {
    h.offline.add('1');
    h.queue
      ..show('1')
      ..show('2');
    await h.fire();

    expect(h.queue.coverFor('2'), isNull);
    expect(h.pending.delay, h.queue.gap * 2);
    await h.fire();
    expect(h.pending.delay, h.queue.gap * 4);

    h.offline.clear();
    await h.fire();

    expect(h.requests, hasLength(3));
    expect(h.requests.last, ['1', '2']);
    expect(h.queue.coverFor('1'), 'https://cdn.example/1.jpg');
    expect(h.queue.coverFor('2'), 'https://cdn.example/2.jpg');
    expect(h.timers.where((t) => !t.cancelled), isEmpty);
  });

  test('the wait between failures stops growing at the cap', () async {
    h.offline.add('1');
    h.queue.show('1');
    for (var i = 0; i < 8; i++) {
      await h.fire();
    }

    expect(h.pending.delay, h.queue.maxBackoff);
  });

  test('only the ids left unanswered are asked again', () async {
    h.unanswered.add('2');
    h.queue
      ..show('1')
      ..show('2');
    await h.fire();

    expect(h.queue.coverFor('1'), 'https://cdn.example/1.jpg');
    h.unanswered.clear();
    await h.fire();

    expect(h.requests.last, ['2']);
    expect(h.queue.coverFor('2'), 'https://cdn.example/2.jpg');
  });

  test('a series answered without a cover is not asked again', () async {
    final queue = SeriesCoverQueue(
      fetch: (ids) async {
        h.requests.add(ids);
        return {for (final id in ids) id: null};
      },
      timer: (delay, callback) {
        final t = _FakeTimer(delay, callback);
        h.timers.add(t);
        return t;
      },
    );
    addTearDown(queue.dispose);
    queue.show('1');
    await h.fire();
    queue.show('1');

    expect(h.requests, hasLength(1));
    expect(queue.coverFor('1'), isNull);
    expect(h.timers.where((t) => !t.cancelled), isEmpty);
  });

  test('disposal cancels the batch still waiting to leave', () {
    h.queue.show('1');
    final pending = h.pending;

    h.queue.dispose();
    h = _Harness();

    expect(pending.cancelled, isTrue);
  });

  test('a batch answered after disposal is ignored', () async {
    final gate = Completer<Map<String, Series?>>();
    var fetched = false;
    var notified = false;
    final queue = SeriesCoverQueue(
      fetch: (_) {
        fetched = true;
        return gate.future;
      },
      settle: Duration.zero,
    )..addListener(() => notified = true);
    queue.show('1');
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(fetched, isTrue);

    queue.dispose();
    gate.complete({'1': _series('1')});
    await pumpEventQueue();

    expect(notified, isFalse);
  });
}
