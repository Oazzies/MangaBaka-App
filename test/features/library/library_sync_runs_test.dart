import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_runs.dart';

void main() {
  test('requests during a run fold into one pass after it', () async {
    final runs = LibrarySyncRuns(Logger('test'));
    final release = Completer<void>();
    var passes = 0;

    final first = runs.track(() => release.future);
    final a = runs.followUp(
      stillWanted: () => true,
      pass: () async => passes++,
    );
    final b = runs.followUp(
      stillWanted: () => true,
      pass: () async => passes++,
    );
    expect(passes, 0);
    release.complete();
    await Future.wait([first, a, b]);

    expect(passes, 1);
    expect(runs.active, isNull);
  });

  test('a pass no longer wanted is dropped', () async {
    final runs = LibrarySyncRuns(Logger('test'));
    final release = Completer<void>();
    var passes = 0;

    final first = runs.track(() => release.future);
    final later = runs.followUp(
      stillWanted: () => false,
      pass: () async => passes++,
    );
    release.complete();
    await Future.wait([first, later]);

    expect(passes, 0);
  });

  test('with nothing running the pass runs at once', () async {
    final runs = LibrarySyncRuns(Logger('test'));
    var passes = 0;
    await runs.followUp(stillWanted: () => true, pass: () async => passes++);
    expect(passes, 1);
  });
}
