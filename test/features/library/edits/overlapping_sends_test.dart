import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';

import 'offline_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = OfflineHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  Future<void> rate(String seriesId, int rating) =>
      h.library.updateLibraryEntryRating(seriesId, rating);

  /// A sync whose sending of series 42 is held up until the server's [arrival] completes.
  Future<void> syncStuckOn42() async {
    h.server.arrival = Completer();
    await h.library.syncLibrary();
    await pumpEventQueue();
    expect(h.puts.map((p) => p.$1), ['42']);
  }

  Future<void> failOn43(int rating) async {
    h.answers = (_) => http.Response('', 503);
    await rate('43', rating);
    h.answers = null;
  }

  test('a sync that ends while the last one is still sending gets its own '
      'changes sent too', () async {
    await h.offline(() => rate('42', 90));
    await h.run(() async {
      await syncStuckOn42();
      await failOn43(80);
      await h.library.syncLibrary();
      final sent = h.library.waitingEditsDone;
      await pumpEventQueue();
      h.server.arrival!.complete();
      await sent;
    });
    expect(h.server.entries[43]!['rating'], 80);
    expect(await h.unsent(), isEmpty);
  });

  test('sending that had to queue leaves what no finished sync has '
      'compared', () async {
    await h.offline(() => rate('42', 90));
    await h.run(() async {
      await syncStuckOn42();
      await h.library.syncLibrary();
      final sent = h.library.waitingEditsDone;
      await failOn43(80);
      h.server
        ..asked = Completer()
        ..page = Completer();
      final next = h.library.syncLibrary();
      await h.server.asked.future;
      h.server.arrival!.complete();
      await sent;
      expect(h.server.entries[43]!['rating'], 50);

      h.server.page!.complete();
      await next;
      await h.library.waitingEditsDone;
    });
    expect(h.server.entries[43]!['rating'], 80);
  });

  test('a value set back after its answer was lost is put right after a '
      'restart offline', () async {
    h.answers = (_) {
      h.server.entries[42]!['rating'] = 90;
      return http.Response('', 500);
    };
    await h.crud.auth.init();
    await h.run(() => rate('42', 90));
    h.answers = null;
    await h.offline(() => rate('42', 50));

    final waiting = WaitingEdits(
      database: h.db,
      sender: h.library.editSender,
      auth: h.crud.auth,
      sync: h.reconnect,
      retryDelays: const [Duration(milliseconds: 20)],
    );
    addTearDown(waiting.dispose);
    await waiting.start();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(h.onServer['rating'], 50);
  });
}
