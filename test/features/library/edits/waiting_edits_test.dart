import 'dart:async';

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';

import 'offline_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = OfflineHarness();
  late WaitingEdits waiting;
  late BackendHealthService health;
  late List<EditNotice> notices;
  var checks = 0;

  setUp(() async {
    await h.setUp();
    await h.crud.auth.init();
    checks = 0;
    health = BackendHealthService(
      probeInterval: const Duration(hours: 1),
      client: MockClient((_) async {
        checks++;
        return http.Response('', h.isOffline ? 530 : 404);
      }),
    );
    waiting = WaitingEdits(
      database: h.db,
      sender: h.library.editSender,
      auth: h.crud.auth,
      health: health,
      sync: () async {
        await h.library.syncLibrary();
        await h.library.waitingEditsDone;
      },
      retryDelays: const [Duration(milliseconds: 20)],
    );
    notices = [];
    waiting.notices.listen(notices.add);
  });
  tearDown(() async {
    waiting.dispose();
    health.dispose();
    await h.tearDown();
  });

  Future<void> start() async {
    await waiting.start();
    await pumpEventQueue();
  }

  Future<void> rate(int rating) =>
      h.library.updateLibraryEntryRating('42', rating);

  Future<void> until(bool Function() isDone) async {
    for (var i = 0; i < 200 && !isDone(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(isDone(), isTrue);
  }

  void show(AppLifecycleState state) =>
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);

  test('lists what waits, and tells so once', () async {
    await h.run(() async {
      await start();
      h.isOffline = true;
      await rate(80);
      await rate(90);
      await h.library.updateLibraryEntryState('42', 'paused');
      await pumpEventQueue();
    });
    final edit = waiting.list.value.single;
    expect((edit.series.id, edit.series.title), ('42', 'Series 42'));
    expect(edit.values, {EntryEdit.rating: 90, EntryEdit.state: 'paused'});
    expect(waiting.list.value.changes, 2);
    expect(notices, [isA<EditSavedOnDevice>()]);
  });

  test('a change saved right away is never listed', () async {
    var longest = 0;
    await h.run(() async {
      await start();
      waiting.list.addListener(() => longest = waiting.list.value.length);
      await rate(90);
      await pumpEventQueue();
    });
    expect(longest, 0);
    expect(notices, isEmpty);
  });

  test(
    'tries again by itself, and only syncs once there is an answer',
    () async {
      await h.run(() async {
        await start();
        h.isOffline = true;
        await rate(90);
        final syncs = h.server.cursors.length;
        await until(() => checks >= 2);
        expect(h.server.cursors, hasLength(syncs));
        expect(h.library.syncStatus.value.error, isNull);

        h.isOffline = false;
        await until(() => waiting.list.value.isEmpty);
      });
      expect(h.onServer['rating'], 90);
    },
  );

  test('goes out as soon as an outage is over', () async {
    await h.run(() async {
      await start();
      h.isOffline = true;
      for (var i = 0; i < 3; i++) {
        health.reportServerFailure(context: 'x', statusCode: 530);
      }
      await rate(90);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(h.puts, isEmpty);
      expect(checks, 0);

      h.isOffline = false;
      health.reportSuccess();
      await until(() => waiting.list.value.isEmpty);
    });
    expect(h.onServer['rating'], 90);
  });

  test('rests in the background and goes on when the app is shown', () async {
    await h.run(() async {
      await start();
      h.isOffline = true;
      await rate(90);
      show(AppLifecycleState.inactive);
      show(AppLifecycleState.hidden);
      await pumpEventQueue();
      final before = checks;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(checks, before);

      h.isOffline = false;
      show(AppLifecycleState.inactive);
      show(AppLifecycleState.resumed);
      await until(() => waiting.list.value.isEmpty);
    });
    expect(h.onServer['rating'], 90);
  });

  test('an edit cut off by closing the app waits after the start', () async {
    await h.offline(() => rate(90));
    await h.db.customStatement('UPDATE unsent_edits_table SET is_waiting = 0');
    await h.run(() async {
      h.isOffline = true;
      await start();
      expect(waiting.list.value.changes, 1);
      expect(notices, isEmpty);
      h.isOffline = false;
      await until(() => waiting.list.value.isEmpty);
    });
    expect(h.puts.map((p) => jsonDecode(p.$2)), [
      {'rating': 90},
    ]);
  });

  test('names the series whose waiting change was refused', () async {
    await h.run(() async {
      await start();
      h.isOffline = true;
      await rate(90);
      await h.library.updateLibraryEntryRating('43', 90);
      await pumpEventQueue();
      h
        ..isOffline = false
        ..answers = (_) => http.Response('', 400);
      await waiting.sendNow();
      await pumpEventQueue();
    });
    expect(notices.whereType<EditRefused>().single.series.map((s) => s.title), [
      'Series 42',
      'Series 43',
    ]);
    expect(waiting.list.value, isEmpty);
  });

  test('a session that ended by itself is told apart', () async {
    h.answers = (_) => http.Response('', 401);
    await h.run(() async {
      await start();
      await rate(90);
      await pumpEventQueue();
    });
    expect(h.crud.auth.isLoggedIn, isFalse);
    expect(waiting.list.value.changes, 1);
    expect(notices, [
      isA<EditSavedOnDevice>().having((n) => n.isSignedIn, 'signed in', false),
    ]);
  });

  test(
    'a change still on its way counts as unsent, and is waited for',
    () async {
      h.server.arrival = Completer();
      await h.run(() async {
        await start();
        final edit = rate(90);
        await pumpEventQueue();
        expect(waiting.list.value, isEmpty);
        expect(waiting.unsent.value, 1);

        var isDone = false;
        final all = waiting.sendAll().whenComplete(() => isDone = true);
        await pumpEventQueue();
        expect(isDone, isFalse);
        h.server.arrival!.complete();
        await Future.wait([all, edit]);
        await pumpEventQueue();
      });
      expect(waiting.unsent.value, 0);
    },
  );

  test('a value set back while it is on its way still counts', () async {
    h.server.arrival = Completer();
    await h.run(() async {
      await start();
      final edits = [rate(90), rate(50)];
      await pumpEventQueue();
      expect(waiting.unsent.value, 1);
      h.server.arrival!.complete();
      await Future.wait(edits);
      await pumpEventQueue();
    });
    expect(h.onServer['rating'], 50);
    expect(waiting.unsent.value, 0);
  });

  test('a value set back after its answer was lost is put right', () async {
    h.answers = (_) {
      h.server.entries[42]!['rating'] = 90;
      return http.Response('', 500);
    };
    await h.run(() async {
      await start();
      await rate(90);
      h.isOffline = true;
      await rate(50);
      await pumpEventQueue();
      expect(waiting.list.value, isEmpty);
      expect(waiting.unsent.value, 1);

      h
        ..isOffline = false
        ..answers = null;
      await waiting.sendAll();
      await pumpEventQueue();
    });
    expect(h.onServer['rating'], 50);
    expect(waiting.unsent.value, 0);
  });

  test('sending everything also takes what an attempt under way has to '
      'leave', () async {
    await h.run(() async {
      await start();
      h.isOffline = true;
      await rate(90);
      h.isOffline = false;
      h.server
        ..asked = Completer()
        ..page = Completer();
      final attempt = waiting.sendNow();
      await h.server.asked.future;
      var isFirst = true;
      h.answers = (r) {
        if (!isFirst) return null;
        isFirst = false;
        return http.Response('', 503);
      };
      await h.library.updateLibraryEntryRating('43', 80);
      final all = waiting.sendAll();
      await pumpEventQueue();
      h.server.page!.complete();
      await Future.wait([attempt, all]);
      await pumpEventQueue();
    });
    expect(h.server.entries[43]!['rating'], 80);
    expect(waiting.unsent.value, 0);
  });
}
