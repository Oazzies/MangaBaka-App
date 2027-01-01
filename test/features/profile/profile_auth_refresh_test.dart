import 'dart:async';
import 'dart:io';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_test_helpers.dart';

/// Holds reads of one key until released, to open the gaps a real platform channel has.
class _GatedStorage extends MemoryAuthStorage {
  final Map<String, Completer<void>> _gates = {};
  final Map<String, Completer<void>> _reached = {};
  final Set<String> failWrites = {};
  final Map<String, Completer<void>> writeGates = {};

  Future<void> hold(String key) {
    _gates[key] = Completer<void>();
    return (_reached[key] = Completer<void>()).future;
  }

  void release(String key) => _gates.remove(key)?.complete();

  @override
  Future<String?> read(String key) async {
    final gate = _gates[key];
    if (gate != null) {
      final reached = _reached[key];
      if (reached != null && !reached.isCompleted) reached.complete();
      await gate.future;
    }
    return super.read(key);
  }

  @override
  Future<void> write(String key, String? value) async {
    if (failWrites.contains(key)) throw const FileSystemException('locked');
    await writeGates[key]?.future;
    return super.write(key, value);
  }
}

void main() {
  late _GatedStorage storage;
  late List<String> refreshedWith;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    storage = _GatedStorage();
    refreshedWith = [];
  });

  ProfileAuthService service(
    Future<TokenResponse?> Function(String refreshToken) refresher,
  ) => ProfileAuthService(
    storage: storage,
    network: FakeAuthNetwork(),
    refresher: (token) {
      refreshedWith.add(token);
      return refresher(token);
    },
  );

  test(
    'a 401 refreshes even when a routine expiry check is already running',
    () async {
      seedSession(storage);
      final auth = service((_) async => tokens('new', refresh: 'refresh-2'));
      var sends = 0;
      Future<void>? recoveryReading;

      final request = auth.sendAuthorized((token) async {
        // Holds the recovery's token read: the gap another caller slips into.
        if (++sends == 1) {
          recoveryReading = storage.hold(AuthStorage.kAccessToken);
        }
        return http.Response('', token == 'new' ? 200 : 401);
      });
      await Future.doWhile(() async {
        await Future<void>.delayed(Duration.zero);
        return recoveryReading == null;
      });
      await recoveryReading;
      final routineChecking = storage.hold(AuthStorage.kAccessTokenExp);
      final routine = auth.getValidAccessToken();
      await routineChecking;
      storage.release(AuthStorage.kAccessToken);
      await Future<void>.delayed(Duration.zero);
      storage.release(AuthStorage.kAccessTokenExp);

      expect((await request).statusCode, 200);
      await routine;
      expect(refreshedWith, ['refresh-1']);
      expect(storage.values[AuthStorage.kAccessToken], 'new');
    },
  );

  group('a rotated refresh token', () {
    test('is never followed by an access token it could not store', () async {
      seedSession(storage, expiresIn: Duration.zero);
      storage.failWrites.add(AuthStorage.kRefreshToken);
      final auth = service((_) async => tokens('new', refresh: 'refresh-2'));

      await expectLater(
        auth.getValidAccessToken(),
        throwsA(isA<AuthException>()),
      );

      expect(storage.values[AuthStorage.kAccessToken], 'old');
      expect(storage.values[AuthStorage.kRefreshToken], 'refresh-1');
    });

    test(
      'that storage refused is still the one the next refresh spends',
      () async {
        seedSession(storage, expiresIn: Duration.zero);
        storage.failWrites.add(AuthStorage.kRefreshToken);
        var round = 0;
        final auth = service(
          (_) async =>
              tokens('new-${++round}', refresh: 'refresh-${round + 1}'),
        );

        await expectLater(auth.getValidAccessToken(), throwsA(anything));
        storage.failWrites.clear();
        expect(await auth.getValidAccessToken(), 'new-2');

        // refresh-1 is retired once the first refresh succeeds server-side.
        expect(refreshedWith, ['refresh-1', 'refresh-2']);
        expect(storage.values[AuthStorage.kRefreshToken], 'refresh-3');
      },
    );
  });

  group('a sign-in', () {
    ProfileAuthService signingIn(
      Future<TokenResponse?> Function(String refreshToken) refresher,
    ) {
      SharedPreferences.setMockInitialValues({});
      return ProfileAuthService(
        storage: storage,
        network: FakeAuthNetwork(),
        clearLibrary: () async {},
        refresher: refresher,
        authorizer: () async => tokens('theirs', refresh: 'refresh-theirs'),
      );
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
            ? refreshed.completeError(
                ApiException(message: '', statusCode: 400),
              )
            : refreshed.complete(tokens('mine', refresh: 'refresh-mine'));
        expect(await token, 'theirs');
        expect(storage.values[AuthStorage.kAccessToken], 'theirs');
        expect(storage.values[AuthStorage.kRefreshToken], 'refresh-theirs');
        expect(auth.isLoggedIn, isTrue);
      });
    }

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
  });

  test('a session cleared during a refresh stays cleared', () async {
    seedSession(storage);
    final gate = Completer<void>();
    var calls = 0;
    final auth = service((_) async {
      if (++calls == 1) {
        // Fresh, but inside the five minute window, so the next check refreshes again.
        return tokens(
          'new',
          refresh: 'refresh-2',
          expiresIn: const Duration(minutes: 1),
        );
      }
      await gate.future;
      return tokens('newer', refresh: 'refresh-3');
    });
    var sends = 0;
    Future<String>? background;

    final request = auth.sendAuthorized((token) async {
      if (++sends == 2) {
        background = auth.getValidAccessToken();
        Timer(const Duration(milliseconds: 20), gate.complete);
      }
      return http.Response('', 401);
    });

    await expectLater(request, throwsA(isA<SessionExpiredException>()));
    await background;

    expect(storage.values, isEmpty);
    expect(auth.isLoggedIn, isFalse);
  });

  group('health reporting', () {
    late BackendHealthService health;

    setUp(() {
      health = BackendHealthService(failureThreshold: 1);
      getIt.registerSingleton<BackendHealthService>(health);
      addTearDown(health.dispose);
    });

    test('a 5xx through sendAuthorized counts against the backend', () async {
      seedSession(storage);
      final auth = service((_) async => tokens('new'));

      await auth.sendAuthorized((_) async => http.Response('', 503));

      expect(health.isDown, isTrue);
    });

    test('a transport failure counts, a 404 does not', () async {
      seedSession(storage);
      final auth = service((_) async => tokens('new'));

      await auth.sendAuthorized((_) async => http.Response('', 404));
      expect(health.status.value, BackendHealthStatus.healthy);

      await expectLater(
        auth.sendAuthorized((_) async => throw const SocketException('down')),
        throwsA(isA<SocketException>()),
      );
      expect(health.isDown, isTrue);
    });
  });
}
