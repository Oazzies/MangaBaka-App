import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_test_helpers.dart';

void main() {
  late MemoryAuthStorage storage;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    storage = MemoryAuthStorage();
  });

  ProfileAuthService service({List<String>? grantedOnLogin}) =>
      ProfileAuthService(
        storage: storage,
        network: FakeAuthNetwork(),
        clearLibrary: () async {},
        refresher: (_) async => tokens('new', refresh: 'refresh-2'),
        authorizer: () async => TokenResponse(
          'fresh',
          'refresh-9',
          DateTime.now().add(const Duration(hours: 1)),
          null,
          'Bearer',
          grantedOnLogin,
          null,
        ),
      );

  test('a new sign-in asks for profile.write and badges', () {
    expect(
      AppConstants.oauthScopes,
      containsAll([
        ...AppConstants.baseOauthScopes,
        ...AppConstants.stackOauthScopes,
        AppConstants.profileWriteScope,
        AppConstants.badgesScope,
      ]),
    );
  });

  test(
    'a session granted before profile.write never refreshes asking for it',
    () async {
      seedSession(storage);
      final earlier = [
        ...AppConstants.baseOauthScopes,
        ...AppConstants.stackOauthScopes,
      ];
      storage.values[AuthStorage.kGrantedScopes] = earlier.join(' ');
      final auth = service();
      await auth.init();

      expect(auth.refreshScopes, earlier);
      expect(auth.hasStackScopes, isTrue);
      expect(auth.hasScopes(const [AppConstants.profileWriteScope]), isFalse);
      expect(auth.hasScopes(const [AppConstants.badgesScope]), isFalse);
    },
  );

  test('a session from before scopes were recorded refreshes with the base '
      'scopes and has none of the later ones', () async {
    seedSession(storage);
    final auth = service();
    await auth.init();

    expect(auth.refreshScopes, AppConstants.baseOauthScopes);
    expect(auth.hasStackScopes, isFalse);
    expect(auth.hasScopes(const [AppConstants.badgesScope]), isFalse);
  });

  test('signing in again records the new grant', () async {
    final auth = service(grantedOnLogin: AppConstants.oauthScopes);
    await auth.login();

    expect(
      auth.hasScopes(const [
        AppConstants.profileWriteScope,
        AppConstants.badgesScope,
      ]),
      isTrue,
    );
    expect(auth.refreshScopes, AppConstants.oauthScopes);
  });

  test('a grant the server narrowed is what the session keeps', () async {
    final narrowed = [
      ...AppConstants.baseOauthScopes,
      AppConstants.badgesScope,
    ];
    final auth = service(grantedOnLogin: narrowed);
    await auth.login();

    expect(auth.hasScopes(const [AppConstants.badgesScope]), isTrue);
    expect(auth.hasScopes(const [AppConstants.profileWriteScope]), isFalse);
    expect(auth.refreshScopes, narrowed);
  });

  test('signed out has no scopes', () {
    expect(service().hasScopes(const ['profile']), isFalse);
  });
}
