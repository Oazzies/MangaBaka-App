import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_test_helpers.dart';

const _ownerKey = 'mangabaka_app_library_owner_id';
const _unverifiedKey = 'mangabaka_app_library_owner_unverified';

class _ScriptedNetwork extends FakeAuthNetwork {
  Object? failWith;
  String id = 'user-1';
  String name = 'name';
  int calls = 0;

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) async {
    calls++;
    await Future<void>.delayed(Duration.zero);
    final error = failWith;
    if (error != null) throw error;
    return MbProfile(
      id: id,
      role: 'user',
      scopes: const [],
      preferredUsername: name,
    );
  }
}

void main() {
  late MemoryAuthStorage storage;
  late _ScriptedNetwork network;
  late List<String> events;
  late bool clearFails;
  late AppDatabase db;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    storage = MemoryAuthStorage();
    network = _ScriptedNetwork();
    events = [];
    clearFails = false;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
  });

  Future<void> leaveEdit() => db.unsentEditsDao.save(
    UnsentEditsTableCompanion.insert(
      seriesId: '1',
      field: 'rating',
      value: '80',
      base: '70',
      editedAtMs: 1,
      account: const Value('user-1'),
    ),
  );

  ProfileAuthService service() {
    final auth = ProfileAuthService(
      storage: storage,
      network: network,
      refresher: (_) async => tokens('new'),
      authorizer: () async => tokens('access', refresh: 'refresh-1'),
      clearLibrary: () async {
        events.add('clear');
        if (clearFails) throw StateError('disk full');
      },
      unsentEdits: db.unsentEditsDao,
    );
    auth.addListener(() => events.add('notify'));
    return auth;
  }

  group('sign-in', () {
    test('an unreadable profile clears the previous library before any '
        'listener hears of the session', () async {
      SharedPreferences.setMockInitialValues({_ownerKey: 'someone-else'});
      network.failWith = Exception('offline');
      final auth = service();

      await auth.login();

      expect(auth.isLoggedIn, isTrue);
      expect(events, ['clear', 'notify']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_ownerKey), isNull);
      expect(prefs.getBool(_unverifiedKey), isTrue);
    });

    test('the next profile load records the owner', () async {
      SharedPreferences.setMockInitialValues({_unverifiedKey: true});
      seedSession(storage);
      final auth = service();

      await auth.fetchProfile(forceRefresh: true);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_ownerKey), 'user-1');
      expect(prefs.getBool(_unverifiedKey), isNull);
    });

    test('a different account clears the library first', () async {
      SharedPreferences.setMockInitialValues({_ownerKey: 'someone-else'});
      final auth = service();

      await auth.login();

      expect(events, ['clear', 'notify']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_ownerKey), 'user-1');
    });

    test(
      'a failed clear keeps the old owner so the check runs again',
      () async {
        SharedPreferences.setMockInitialValues({_ownerKey: 'someone-else'});
        clearFails = true;
        final auth = service();

        await auth.login();

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(_ownerKey), 'someone-else');
        expect(prefs.getBool(_unverifiedKey), isTrue);

        clearFails = false;
        events.clear();
        await auth.fetchProfile(forceRefresh: true);
        expect(events.first, 'clear');
        expect(prefs.getString(_ownerKey), 'user-1');
      },
    );

    test('sync is refused while another account\'s library could not be '
        'cleared, and allowed once a retry clears it', () async {
      SharedPreferences.setMockInitialValues({_ownerKey: 'someone-else'});
      clearFails = true;
      final auth = service();
      await auth.login();

      await expectLater(
        auth.ensureLibraryOwner(),
        throwsA(isA<AuthException>()),
      );

      clearFails = false;
      await auth.ensureLibraryOwner();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_ownerKey), 'user-1');
    });

    test('the same account keeps its library', () async {
      SharedPreferences.setMockInitialValues({_ownerKey: 'user-1'});
      await leaveEdit();
      final auth = service();

      await auth.login();

      expect(events, ['notify']);
      expect(await db.unsentEditsDao.all(), hasLength(1));
    });
  });

  group('fetchProfile', () {
    test('concurrent callers share one request', () async {
      SharedPreferences.setMockInitialValues({});
      seedSession(storage);
      final auth = service();

      await Future.wait([
        auth.fetchProfile(forceRefresh: true),
        auth.fetchProfile(forceRefresh: true),
      ]);

      expect(network.calls, 1);
    });

    test('notifies only when the profile changed', () async {
      SharedPreferences.setMockInitialValues({});
      seedSession(storage);
      final auth = service();

      await auth.fetchProfile(forceRefresh: true);
      await auth.fetchProfile(forceRefresh: true);
      expect(events, ['notify']);

      network.name = 'renamed';
      await auth.fetchProfile(forceRefresh: true);
      expect(events, ['notify', 'notify']);
    });
  });

  group('logout', () {
    setUp(
      () => dotenv.loadFromString(envString: 'MANGABAKA_APP_CLIENT_ID=client'),
    );

    test('revokes the refresh token and clears the session', () async {
      SharedPreferences.setMockInitialValues({_ownerKey: 'user-1'});
      await leaveEdit();
      seedSession(storage);
      final auth = service();

      await auth.logout();

      expect(network.revoked, ['refresh-1']);
      expect(storage.values, isEmpty);
      expect(auth.isLoggedIn, isFalse);
      expect(await db.unsentEditsDao.all(), isEmpty);
    });

    test('does not wait for the revocation', () async {
      SharedPreferences.setMockInitialValues({});
      seedSession(storage);
      final never = Completer<void>();
      final auth = ProfileAuthService(
        storage: storage,
        network: _HangingRevoke(never.future),
        clearLibrary: () async {},
      );

      await auth.logout().timeout(const Duration(seconds: 1));

      expect(storage.values[AuthStorage.kAccessToken], isNull);
    });
  });
}

class _HangingRevoke extends FakeAuthNetwork {
  final Future<void> _never;

  _HangingRevoke(this._never);

  @override
  Future<void> revokeRefreshToken(
    String refreshToken, {
    required String clientId,
  }) => _never;
}
