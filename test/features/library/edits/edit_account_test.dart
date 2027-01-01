import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../profile/auth_test_helpers.dart';
import 'offline_harness.dart';

class _SlowProfile extends FakeAuthNetwork {
  Completer<String> id = Completer();

  void fail() {
    id.future.ignore();
    id.completeError(StateError('tunnel'));
  }

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) async =>
      MbProfile(id: await id.future, role: 'user', scopes: const []);
}

void main() {
  final h = OfflineHarness();
  late _SlowProfile network;
  late ProfileAuthService auth;

  setUp(() async {
    await h.setUp();
    network = _SlowProfile();
    auth = ProfileAuthService(
      storage: MemoryAuthStorage(),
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
}
