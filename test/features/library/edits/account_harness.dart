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

class SlowProfile extends FakeAuthNetwork {
  Completer<String> id = Completer();

  void fail([Object? error]) {
    id.future.ignore();
    id.completeError(error ?? StateError('tunnel'));
  }

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) async =>
      MbProfile(id: await id.future, role: 'user', scopes: const []);
}

/// The library with the real sign-in, which ends with the tokens 'access' and 'refresh-1'.
class AccountHarness extends OfflineHarness {
  late SlowProfile network;
  late GatedStorage storage;
  late ProfileAuthService auth;

  /// Run around the clearing of the library.
  Future<void> Function()? beforeClear;
  Future<void> Function()? afterClear;

  @override
  Future<void> setUp() async {
    await super.setUp();
    network = SlowProfile();
    storage = GatedStorage();
    beforeClear = null;
    afterClear = null;
    auth = ProfileAuthService(
      storage: storage,
      network: network,
      unsentEdits: db.unsentEditsDao,
      refresher: (_) async => tokens('new'),
      authorizer: () async => tokens('access', refresh: 'refresh-1'),
      clearLibrary: () async {
        await beforeClear?.call();
        await library.clearLibrary();
        await afterClear?.call();
      },
    );
    crud.service = LibraryService(auth: auth, database: db);
    getIt.registerSingleton<LibraryService>(library);
  }

  Future<void> ownedBy(String id) async =>
      (await SharedPreferences.getInstance()).setString(
        LibraryOwner.ownerKey,
        id,
      );

  Future<void> wait() async {
    await offline(
      () => library.updateLibraryEntryProgress('42', progressChapter: 11),
    );
    expect(await unsent(), ['progress_chapter']);
  }
}
