import 'dart:async';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_test_helpers.dart';

class _FailsOnce extends FakeAuthNetwork {
  final Completer<MbProfile> first = Completer();
  int calls = 0;

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) =>
      ++calls == 1 ? first.future : super.fetchProfile(send);
}

/// Somebody signs in while the tokens of the session before are still in use.
void main() {
  late GatedStorage storage;
  late List<String> refreshedWith;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    storage = GatedStorage();
    refreshedWith = [];
  });

  ProfileAuthService signingIn(
    Future<TokenResponse?> Function(String refreshToken) refresher, {
    AuthNetworkClient? network,
  }) => ProfileAuthService(
    storage: storage,
    network: network ?? FakeAuthNetwork(),
    clearLibrary: () async {},
    refresher: (token) {
      refreshedWith.add(token);
      return refresher(token);
    },
    authorizer: () async => tokens('theirs', refresh: 'refresh-theirs'),
  );

  void expectTheirs(ProfileAuthService auth) {
    expect(storage.values[AuthStorage.kAccessToken], 'theirs');
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-theirs');
    expect(auth.isLoggedIn, isTrue);
  }

  for (final isRefused in const [false, true]) {
    test('outlives a refresh begun before it, refused: $isRefused', () async {
      seedSession(storage, expiresIn: Duration.zero);
      final refreshed = Completer<TokenResponse?>();
      final auth = signingIn((_) => refreshed.future);
      final token = auth.getValidAccessToken();
      await pumpEventQueue();
      await auth.login();
      isRefused
          ? refreshed.completeError(ApiException(message: '', statusCode: 400))
          : refreshed.complete(tokens('mine', refresh: 'refresh-mine'));
      expect(await token, 'theirs');
      expectTheirs(auth);
    });
  }

  test('keeps its refresh token from a refresh begun before it', () async {
    seedSession(storage, expiresIn: Duration.zero);
    final auth = signingIn((_) async => tokens('x', refresh: 'refresh-x'));
    final reading = storage.hold(AuthStorage.kRefreshToken);
    final token = auth.getValidAccessToken();
    await reading;
    await auth.login();
    storage.release(AuthStorage.kRefreshToken);
    expect(await token, 'theirs');
    expect(refreshedWith, isEmpty);
    expectTheirs(auth);
  });

  test('waits for refreshed tokens that are being stored', () async {
    seedSession(storage, expiresIn: Duration.zero);
    final auth = signingIn((_) async => tokens('mine', refresh: 'refresh-me'));
    final access = storage.writeGates[AuthStorage.kAccessToken] = Completer();
    final token = auth.getValidAccessToken();
    await pumpEventQueue();
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-me');
    storage.writeGates.clear();
    final login = auth.login();
    await pumpEventQueue();
    access.complete();
    await Future.wait([login, token]);
    expectTheirs(auth);
  });

  test('stores all its tokens before one is refreshed', () async {
    seedSession(storage);
    final auth = signingIn(
      (_) async => tokens('theirs-2', refresh: 'refresh-theirs-2'),
    );
    final access = storage.writeGates[AuthStorage.kAccessToken] = Completer();
    final answer = Completer<http.Response>();
    var sends = 0;
    final request = auth.sendAuthorized(
      (_) async => ++sends == 1 ? answer.future : http.Response('', 200),
    );
    await pumpEventQueue();
    final login = auth.login();
    await pumpEventQueue();
    storage.writeGates.clear();
    answer.complete(http.Response('', 401));
    await pumpEventQueue();
    access.complete();
    await Future.wait([login, request]);
    expect(storage.values[AuthStorage.kAccessToken], 'theirs-2');
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-theirs-2');
  });

  test('is not ended by the last refusal of the session before', () async {
    seedSession(storage);
    final auth = signingIn((_) async => tokens('mine', refresh: 'refresh-me'));
    final answer = Completer<http.Response>();
    var sends = 0;
    final request = auth.sendAuthorized(
      (_) async => ++sends == 1 ? http.Response('', 401) : answer.future,
    );
    await pumpEventQueue();
    expect(sends, 2);
    await auth.login();
    answer.complete(http.Response('', 401));
    await expectLater(request, throwsA(isA<SessionExpiredException>()));
    expectTheirs(auth);
  });

  for (final key in [AuthStorage.kRefreshToken, AuthStorage.kAccessToken]) {
    test('leaves no tokens of two accounts when $key is not stored', () async {
      seedSession(storage);
      storage.failWrites.add(key);
      final auth = signingIn((_) async => tokens('theirs-2'));
      await expectLater(auth.login(), throwsA(isA<AuthException>()));
      expect(storage.values, isEmpty);
      expect(auth.isLoggedIn, isFalse);
      await expectLater(
        auth.getValidAccessToken(),
        throwsA(isA<AuthException>()),
      );
      expect(refreshedWith, isEmpty);
    });
  }

  test('reads its own account when the one before could not be', () async {
    seedSession(storage);
    final network = _FailsOnce();
    final auth = signingIn((_) async => null, network: network);
    final before = auth.fetchProfile(forceRefresh: true);
    await pumpEventQueue();
    final login = auth.login();
    await pumpEventQueue();
    network.first.completeError(SessionExpiredException());
    await Future.wait([login, before]);
    expect(network.calls, 2);
    expect(await auth.libraryOwnerId(), 'user-1');
  });
}
