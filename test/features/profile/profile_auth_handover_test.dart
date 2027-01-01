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

import 'auth_test_helpers.dart';

class _CountedProfile extends FakeAuthNetwork {
  int loads = 0;

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) {
    loads++;
    return super.fetchProfile(send);
  }
}

void main() {
  late MemoryAuthStorage storage;
  late _CountedProfile network;
  late Completer<TokenResponse?> renewal;
  late int renewals;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    storage = MemoryAuthStorage();
    network = _CountedProfile();
    renewal = Completer();
    renewals = 0;
  });

  ProfileAuthService service() => ProfileAuthService(
    storage: storage,
    network: network,
    refresher: (_) {
      renewals++;
      return renewal.future;
    },
  );

  test('a renewal under way is stored before the handover', () async {
    seedSession(storage, expiresIn: Duration.zero);
    final auth = service();
    unawaited(auth.getValidAccessToken());
    await pumpEventQueue();
    expect(renewals, 1);

    var isHandedOver = false;
    final handover = auth.retire().then((_) => isHandedOver = true);
    await pumpEventQueue();
    expect(isHandedOver, isFalse);

    renewal.complete(tokens('new', refresh: 'refresh-2'));
    await handover;
    expect(storage.values[AuthStorage.kAccessToken], 'new');
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-2');
  });

  test('no renewal starts after it, and the session stays', () async {
    seedSession(storage, expiresIn: Duration.zero);
    final auth = service();
    await auth.retire();
    await expectLater(
      auth.sendAuthorized((_) async => http.Response('', 200)),
      throwsA(isA<AuthException>()),
    );
    expect(renewals, 0);
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-1');
  });

  test('a 401 after it does not renew either', () async {
    seedSession(storage);
    final auth = service();
    await auth.retire();
    await expectLater(
      auth.sendAuthorized((_) async => http.Response('', 401)),
      throwsA(isA<AuthException>()),
    );
    expect(renewals, 0);
    expect(storage.values[AuthStorage.kRefreshToken], 'refresh-1');
  });

  test('restoring a session asks the server nothing, and keeps its '
      'scopes', () async {
    seedSession(storage);
    storage.values[AuthStorage.kGrantedScopes] = 'openid library.write';
    final auth = service();
    expect(await auth.restoreSession(), isTrue);
    await pumpEventQueue();
    expect(auth.isLoggedIn, isTrue);
    expect(auth.refreshScopes, ['openid', 'library.write']);
    expect(network.loads, 0);

    await auth.init();
    await pumpEventQueue();
    expect(network.loads, 1);
  });
}
