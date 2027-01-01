import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../profile/auth_test_helpers.dart';
import 'offline_harness.dart';

class _SlowProfile extends FakeAuthNetwork {
  Completer<String> id = Completer();

  void fail([Object? error]) {
    id.future.ignore();
    id.completeError(error ?? StateError('tunnel'));
  }

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) async =>
      MbProfile(id: await id.future, role: 'user', scopes: const []);
}

/// Writes a key once the gate on it opens.
class _SlowStorage extends MemoryAuthStorage {
  final gates = <String, Completer<void>>{};

  @override
  Future<void> write(String key, String? value) async {
    await gates[key]?.future;
    await super.write(key, value);
  }
}

void main() {
  final h = OfflineHarness();
  late _SlowProfile network;
  late _SlowStorage storage;
  late ProfileAuthService auth;

  setUp(() async {
    await h.setUp();
    network = _SlowProfile();
    storage = _SlowStorage();
    auth = ProfileAuthService(
      storage: storage,
      network: network,
      unsentEdits: h.db.unsentEditsDao,
      refresher: (_) async => tokens('new'),
      authorizer: () async => tokens('access', refresh: 'refresh-1'),
    );
    h.crud.service = LibraryService(auth: auth, database: h.db);
    getIt.registerSingleton<LibraryService>(h.library);
  });
  tearDown(h.tearDown);

  Future<void> ownedBy(String id) async =>
      (await SharedPreferences.getInstance()).setString(
        LibraryOwner.ownerKey,
        id,
      );

  Future<void> wait() async {
    await h.offline(
      () => h.library.updateLibraryEntryProgress('42', progressChapter: 11),
    );
    expect(await h.unsent(), ['progress_chapter']);
  }

  for (final (who, chapter) in [('someone-else', 10), ('me', 11)]) {
    test('while $who signs in nothing goes out before the account is '
        'known', () async {
      await ownedBy('me');
      await wait();
      await h.run(() async {
        final login = auth.login();
        await pumpEventQueue();
        final sync = h.library.syncLibrary().catchError((Object _) {});
        await pumpEventQueue();
        expect(h.puts, isEmpty);

        network.id.complete(who);
        await login;
        await sync;
        await h.library.syncLibrary();
        await h.library.waitingEditsDone;
      });
      expect(h.onServer['progress_chapter'], chapter);
      expect(await h.unsent(), isEmpty);
    });
  }

  for (final (status, signsOut) in const [
    (401, true),
    (401, false),
    (429, true),
    (429, false),
  ]) {
    test('an edit answered $status is not repeated for who signed in '
        'meanwhile, after a sign-out: $signsOut', () async {
      await ownedBy('me');
      seedSession(storage, access: 'mine');
      final answer = Completer<http.Response>();
      final senders = <String?>[];
      await h.crud.withServer(
        (r) async {
          if (r.method != 'PUT') return h.server.call(r);
          senders.add(r.headers['Authorization']);
          return senders.length == 1 ? answer.future : h.server.call(r);
        },
        () async {
          final edit = h.library.updateLibraryEntryProgress(
            '42',
            progressChapter: 11,
          );
          await pumpEventQueue();
          expect(senders, ['Bearer mine']);
          if (signsOut) await auth.logout();
          network.id.complete('someone-else');
          await auth.login();
          answer.complete(
            http.Response('', status, headers: {'retry-after': '0'}),
          );
          await edit;
        },
      );
      expect(senders, ['Bearer mine']);
      expect(h.onServer['progress_chapter'], 10);
    });
  }

  test('an edit made while the tokens of somebody else are stored never goes '
      'out with them', () async {
    await ownedBy('me');
    seedSession(storage, access: 'mine');
    final refresh = storage.gates[AuthStorage.kRefreshToken] = Completer();
    final expiry = storage.gates[AuthStorage.kAccessTokenExp] = Completer();
    network.id.complete('me');
    final answer = Completer<http.Response>();
    final senders = <String?>[];
    await h.crud.withServer(
      (r) async {
        if (r.method != 'PUT') return h.server.call(r);
        senders.add(r.headers['Authorization']);
        return senders.length == 1 ? answer.future : h.server.call(r);
      },
      () async {
        final login = auth.login();
        await pumpEventQueue();
        final edit = h.library.updateLibraryEntryProgress(
          '42',
          progressChapter: 11,
        );
        await pumpEventQueue();
        refresh.complete();
        await pumpEventQueue();
        expect(storage.values[AuthStorage.kAccessToken], 'access');
        answer.complete(http.Response('', 429, headers: {'retry-after': '0'}));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        network.id = Completer()..complete('someone-else');
        expiry.complete();
        await Future.wait([login, edit]);
      },
    );
    expect(senders, isNot(contains('Bearer access')));
    expect(await auth.libraryOwnerId(), 'someone-else');
    expect(await h.unsent(), isEmpty);
  });

  test('a tap taken back while signed out never lowers the website', () async {
    await ownedBy('me');
    for (final chapter in const [11, 10]) {
      await h.run(
        () => h.library.updateLibraryEntryProgress(
          '42',
          progressChapter: chapter,
        ),
      );
    }
    h.onWebsite({'progress_chapter': 11}, later: false);
    network.id.complete('me');
    await h.run(auth.login);
    await h.reconnect();
    expect(h.onServer['progress_chapter'], 11);
    expect(h.puts, isEmpty);
  });

  test('a sign-in whose profile cannot be read keeps what waits', () async {
    await ownedBy('me');
    await wait();
    network.fail();
    await h.run(auth.login);
    expect(await h.unsent(), ['progress_chapter']);
    await h.run(() => h.library.syncLibrary().catchError((Object _) {}));
    expect(h.puts, isEmpty);

    network.id = Completer()..complete('me');
    await h.reconnect();
    expect(h.onServer['progress_chapter'], 11);
  });

  test(
    'an edit from before the account was known is sent once it is',
    () async {
      network.fail();
      await h.run(auth.login);
      await h.reconnect();
      await wait();

      network.id = Completer()..complete('me');
      await h.run(() => auth.fetchProfile(forceRefresh: true));
      expect(await h.unsent(), ['progress_chapter']);
      await h.reconnect();
      expect(h.onServer['progress_chapter'], 11);
    },
  );

  test(
    'a session from before accounts were recorded keeps to its own',
    () async {
      seedSession(storage);
      storage.values[AuthStorage.kProfileCache] = jsonEncode(
        MbProfile(id: 'me', role: 'user', scopes: const []).toJson(),
      );
      network.fail();
      await h.run(auth.init);
      await wait();

      await h.run(auth.login);
      await h.run(() async {
        await h.library.syncLibrary().catchError((Object _) {});
        await h.library.waitingEditsDone;
      });
      expect(h.puts, isEmpty);

      network.id = Completer()..complete('someone-else');
      await h.reconnect();
      expect(h.puts, isEmpty);
      expect(await h.unsent(), isEmpty);
    },
  );

  test('an account read with the tokens from before a sign-in does not '
      'count', () async {
    await ownedBy('me');
    seedSession(storage);
    await h.run(() async {
      final before = network.id;
      final load = auth.fetchProfile(forceRefresh: true);
      await pumpEventQueue();
      network.id = Completer()..complete('someone-else');
      final login = auth.login();
      await pumpEventQueue();
      before.complete('me');
      await Future.wait([load, login]);
    });
    expect(auth.cachedProfile?.id, 'someone-else');
    expect(await auth.libraryOwnerId(), 'someone-else');
  });

  test('without a session or a known account an edit fails at once', () async {
    await expectLater(
      h.run(
        () => h.library.updateLibraryEntryProgress('42', progressChapter: 11),
      ),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(await h.unsent(), isEmpty);
    expect((await h.shown())['progress_chapter'], 10);
  });

  test('an account that cannot be read is no verdict on an edit', () async {
    await ownedBy('me');
    await wait();
    network.fail(ApiException(message: '', statusCode: 404));
    await h.run(auth.login);
    await h.run(() => h.library.updateLibraryEntryRating('43', 90));
    expect(await h.unsent(), ['progress_chapter', 'rating']);
  });
}
