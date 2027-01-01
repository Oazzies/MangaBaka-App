import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';

import '../../profile/auth_test_helpers.dart';
import 'account_harness.dart';

/// 'me' owns the library while 'someone-else' signs in.
void main() {
  final h = AccountHarness();
  final senders = <String?>[];

  setUp(() async {
    await h.setUp();
    await h.ownedBy('me');
    seedSession(h.storage, access: 'mine');
    senders.clear();
  });
  tearDown(h.tearDown);

  Future<void> run(Future<void> Function() body) => h.crud.withServer((r) {
    if (r.method == 'PUT') senders.add(r.headers['Authorization']);
    return h.server.call(r);
  }, body);

  Future<void> edit() =>
      h.library.updateLibraryEntryProgress('42', progressChapter: 11);

  Future<void> expectNothingSent() async {
    expect(senders, isNot(contains('Bearer access')));
    expect(h.onServer['progress_chapter'], 10);
    expect(await h.auth.libraryOwnerId(), 'someone-else');
    expect(await h.unsent(), isEmpty);
  }

  test('an edit made while the new tokens are stored', () async {
    final refresh = h.storage.writeGates[AuthStorage.kRefreshToken] =
        Completer();
    final expiry = h.storage.writeGates[AuthStorage.kAccessTokenExp] =
        Completer();
    h.network.id.complete('me');
    await run(() async {
      final login = h.auth.login();
      await pumpEventQueue();
      final edited = edit();
      await pumpEventQueue();
      refresh.complete();
      await pumpEventQueue();
      expect(h.storage.values[AuthStorage.kAccessToken], 'access');
      h.network.id = Completer()..complete('someone-else');
      expiry.complete();
      await Future.wait([login, edited]);
    });
    await expectNothingSent();
  });

  test('an edit made after the earlier account was read once more', () async {
    final caching = h.storage.writeGates[AuthStorage.kProfileCache] =
        Completer();
    h.network.id.complete('me');
    await run(() async {
      final load = h.auth.fetchProfile(forceRefresh: true);
      await pumpEventQueue();
      h.network.id = Completer();
      final login = h.auth.login();
      await pumpEventQueue();
      h.storage.writeGates.clear();
      caching.complete();
      await pumpEventQueue();
      final edited = edit();
      await pumpEventQueue();
      expect(senders, isEmpty);
      h.network.id.complete('someone-else');
      await Future.wait([load, login, edited]);
    });
    await expectNothingSent();
  });

  for (final isCleared in const [false, true]) {
    test('an edit made while the library changes hands, already cleared: '
        '$isCleared', () async {
      final changing = Completer<void>();
      isCleared
          ? h.afterClear = () => changing.future
          : h.beforeClear = () => changing.future;
      h.network.id.complete('someone-else');
      await run(() async {
        final login = h.auth.login();
        await pumpEventQueue();
        final edited = expectLater(
          edit(),
          isCleared ? throwsA(isA<AuthException>()) : completes,
        );
        await pumpEventQueue();
        changing.complete();
        await Future.wait([login, edited]);
      });
      await expectNothingSent();
    });
  }
}
