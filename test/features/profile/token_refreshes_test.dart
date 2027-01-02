import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/services/auth/token_refreshes.dart';

void main() {
  late List<bool> started;
  late List<Completer<void>> answers;
  late TokenRefreshes refreshes;

  setUp(() {
    started = [];
    answers = [];
    refreshes = TokenRefreshes(({required force}) {
      started.add(force);
      answers.add(Completer());
      return answers.last.future;
    });
  });

  test('callers share the one under way', () async {
    final first = refreshes.run();
    expect(refreshes.run(), same(first));
    expect(started, [false]);

    answers.single.complete();
    await first;
    expect(refreshes.current, isNull);
    unawaited(refreshes.run());
    expect(started, [false, false]);
  });

  test('a forced one follows a check, and is shared as well', () async {
    unawaited(refreshes.run().catchError((Object _) {}));
    final forced = refreshes.run(force: true);
    expect(refreshes.run(force: true), same(forced));
    expect(started, [false]);

    answers.first.completeError(StateError('offline'));
    await pumpEventQueue();
    expect(started, [false, true]);
    answers.last.complete();
    await forced;
    expect(refreshes.current, isNull);
  });

  test('none starts once retired, and the one under way can end', () async {
    final last = refreshes.run();
    refreshes.retire();
    await expectLater(refreshes.run(), throwsA(isA<AuthException>()));
    expect(started, [false]);
    expect(refreshes.current, same(last));
    answers.single.complete();
    await last;
  });
}
