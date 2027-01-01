import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/services/edits/series_turns.dart';

void main() {
  test('one series takes turns, another does not wait', () async {
    final turns = SeriesTurns();
    final done = <String>[];
    final first = Completer<void>();
    unawaited(turns.run('1', () => first.future.then((_) => done.add('a'))));
    unawaited(turns.run('1', () async => done.add('b')));
    await turns.run('2', () async => done.add('other'));
    expect(done, ['other']);

    first.complete();
    await turns.idle;
    expect(done, ['other', 'a', 'b']);
  });

  test('a turn that fails does not hold up the next', () async {
    final turns = SeriesTurns();
    final failed = turns.run('1', () async => throw StateError('no'));
    final next = turns.run('1', () async => 'next');
    await expectLater(failed, throwsStateError);
    expect(await next, 'next');
  });
}
