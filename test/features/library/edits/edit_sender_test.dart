import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_failure.dart';

import '../library_feed_fake.dart';
import 'offline_harness.dart';

void main() {
  final h = OfflineHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  for (final MapEntry(key: field, value: (value, edit))
      in libraryEdits.entries) {
    test('$field changed offline stays, and is sent later', () async {
      await h.offline(() => edit(h.library));
      expect((await h.shown())[field], value);
      expect(h.puts, isEmpty);

      await h.reconnect();
      expect(h.puts.map((p) => jsonDecode(p.$2)), [
        {field: value},
      ]);
      expect(h.onServer[field], value);
      expect((await h.shown()), h.onServer);
      expect(await h.unsent(), isEmpty);
    });
  }

  test('several taps become one update with the last number', () async {
    await h.offline(() async {
      for (final chapter in [11, 12, 13]) {
        await h.library.updateLibraryEntryProgress(
          '42',
          progressChapter: chapter,
        );
      }
    });
    await h.reconnect();
    expect(h.puts.map((p) => p.$2), ['{"progress_chapter":13}']);
  });

  test('an edit set back before it was sent sends nothing', () async {
    await h.offline(() async {
      await h.library.updateLibraryEntryProgress('42', progressChapter: 11);
      await h.library.updateLibraryEntryProgress('42', progressChapter: 10);
    });
    await h.reconnect();
    expect(h.puts, isEmpty);
    expect(await h.unsent(), isEmpty);
    expect((await h.shown())['progress_chapter'], 10);
  });

  for (final (how, status) in const [
    ('without a connection', null),
    ('that was blocked', 403),
    ('while the server was busy', 429),
  ]) {
    test('a tap taken back after a try $how never lowers the '
        'website', () async {
      h
        ..isOffline = status == null
        ..answers = (_) =>
            http.Response('', status!, headers: {'retry-after': '60'});
      for (final chapter in const [11, 10]) {
        await h.run(
          () => h.library.updateLibraryEntryProgress(
            '42',
            progressChapter: chapter,
          ),
        );
      }
      h
        ..isOffline = false
        ..answers = null
        ..puts.clear()
        ..onWebsite({'progress_chapter': 11}, later: false);
      await h.reconnect();
      expect(h.onServer['progress_chapter'], 11);
      expect((await h.shown())['progress_chapter'], 11);
      expect(h.puts, isEmpty);
    });
  }

  for (final status in const [302, 403, 408, 500, 503]) {
    test('an edit waits while the server answers $status', () async {
      h.answers = (_) => http.Response('', status);
      await h.run(() => h.library.updateLibraryEntryRating('42', 90));
      expect((await h.shown())['rating'], 90);

      h.answers = null;
      await h.reconnect();
      expect(h.onServer['rating'], 90);
    });
  }

  test('a refused edit throws and is not kept', () async {
    h.answers = (_) => http.Response('', 400);
    await expectLater(
      h.run(() => h.library.updateLibraryEntryRating('42', 90)),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'UPDATE_RATING_FAILED',
        ),
      ),
    );
    expect((await h.shown())['rating'], 50);
    expect(await h.unsent(), isEmpty);
  });

  test('a waiting edit the server refuses later is undone and told', () async {
    final refused = <String>[];
    h.library.editSender.onRefused = refused.addAll;
    await h.offline(() => h.library.updateLibraryEntryRating('42', 90));
    h.answers = (_) => http.Response('', 400);
    await h.reconnect();
    expect(refused, ['42']);
    expect((await h.shown())['rating'], 50);
    expect(await h.unsent(), isEmpty);
  });

  test('one refused value does not take the other changes with it', () async {
    final refused = <String>[];
    h.library.editSender.onRefused = refused.addAll;
    await h.offline(() async {
      await h.library.updateLibraryEntryProgress('42', progressChapter: 12000);
      await h.library.updateLibraryEntryNote('42', 'a long note');
      await h.library.updateLibraryEntryRating('42', 90);
    });
    h.answers = (r) =>
        r.body.contains('progress_chapter') ? http.Response('', 400) : null;
    await h.reconnect();
    expect(h.onServer, containsPair('note', 'a long note'));
    expect(h.onServer, containsPair('rating', 90));
    expect(await h.shown(), h.onServer);
    expect(refused, ['42']);
    expect(await h.unsent(), isEmpty);
  });

  test(
    'a value that is blocked on its way does not hold up the others',
    () async {
      await h.offline(() async {
        await h.library.updateLibraryEntryNote('42', '<blocked>');
        await h.library.updateLibraryEntryRating('42', 90);
        await h.library.updateLibraryEntryState('42', 'paused');
      });
      h.answers = (r) =>
          r.body.contains('<blocked>') ? http.Response('', 403) : null;
      await h.reconnect();
      expect(h.onServer, containsPair('rating', 90));
      expect(h.onServer, containsPair('state', 'paused'));
      expect(await h.unsent(), ['note']);
      expect((await h.shown())['note'], '<blocked>');
    },
  );

  test('only an answer of the server counts as a refusal', () {
    expect(EditFailure.isRefusal(DatabaseException(message: 'full')), isFalse);
    expect(EditFailure.isRefusal(StateError('bug')), isFalse);
    expect(
      EditFailure.isRefusal(ApiException(message: '', statusCode: 400)),
      isTrue,
    );
  });

  test('an edit may have arrived unless the connection never came about', () {
    NetworkException lost(Object cause) =>
        NetworkException(message: '', originalError: cause);
    for (final (error, neverArrived) in [
      (lost(const SocketException('Failed host lookup: host')), true),
      (lost(const SocketException('Connection failed')), true),
      (lost(const SocketException('Connection reset by peer')), false),
      (lost(http.ClientException('Connection closed')), false),
      (NetworkException(message: '', code: 'TIMEOUT'), false),
      (ApiException(message: '', statusCode: 502), false),
    ]) {
      expect(EditFailure.neverArrived(error), neverArrived, reason: '$error');
    }
  });

  test('one refused series does not hold up the others', () async {
    await h.offline(() async {
      await h.library.updateLibraryEntryRating('42', 90);
      await h.library.updateLibraryEntryRating('43', 70);
    });
    h.answers = (r) =>
        r.url.path.endsWith('/42') ? http.Response('', 400) : null;
    await h.reconnect();
    expect(h.server.entries[43]!['rating'], 70);
  });

  test('a later edit of a waiting series is not sent on its own', () async {
    await h.offline(() => h.library.updateLibraryEntryRating('42', 90));
    await h.run(
      () => h.library.updateLibraryEntryProgress('42', progressChapter: 11),
    );
    expect(h.puts, isEmpty);
    await h.reconnect();
    expect(h.puts.map((p) => jsonDecode(p.$2)), [
      {'rating': 90, 'progress_chapter': 11},
    ]);
  });

  test('an edit without an answer that did arrive is not a clash', () async {
    h.answers = (r) {
      h.onWebsite((jsonDecode(r.body) as Map).cast(), later: true);
      return http.Response('', 504);
    };
    await h.run(() => h.library.updateLibraryEntryNote('42', 'first'));
    h.answers = null;
    await h.run(() => h.library.updateLibraryEntryNote('42', 'second'));
    await h.reconnect();
    expect(h.onServer['note'], 'second');
  });

  test('removing a series drops what waited for it', () async {
    await h.offline(() => h.library.updateLibraryEntryRating('42', 90));
    await h.run(() => h.library.deleteEntry('42'));
    expect(await h.unsent(), isEmpty);
    await h.reconnect();
    expect(h.puts, isEmpty);
  });

  test('an edit of another account is never sent', () async {
    await h.offline(() => h.library.updateLibraryEntryRating('42', 90));
    await h.db.customStatement(
      "UPDATE unsent_edits_table SET account = 'someone-else'",
    );
    await h.reconnect();
    expect(h.puts, isEmpty);
  });
}
