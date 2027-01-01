import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_rate_limiter.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_time.dart';

class _Recording extends ApiRateLimiter {
  _Recording() : super.unlimited();

  final List<String> paths = [];

  @override
  Future<RateSlot?> acquire(Uri url) {
    paths.add(url.path);
    return super.acquire(url);
  }
}

class _Auth extends Fake implements ProfileAuthService {
  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('tok');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Recording limiter;
  final ok = MockClient((_) async => http.Response('{"data": []}', 200));
  final api = Uri.parse('${AppConstants.baseApiUrl}/series/1');

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => '.',
        );
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    limiter = _Recording();
    ApiRateLimiter.shared = limiter;
  });

  tearDown(() => ApiRateLimiter.shared = ApiRateLimiter.unlimited());

  group('every request to the API passes the shared limiter', () {
    test('ApiClient', () async {
      await ApiClient(client: ok).send(api, operation: 'fetch');
      expect(limiter.paths, [api.path]);
    });

    test('AuthorizedApi', () async {
      await AuthorizedApi(
        auth: _Auth.new,
        client: ok,
      ).send('fetch', (c, h) => c.get(api, headers: h));
      expect(limiter.paths, [api.path]);
    });

    test('the library series lookup', () async {
      await http.runWithClient(
        () => LibrarySeriesClient(logger: Logger('test')).fetch(['1']),
        () => ok,
      );
      expect(limiter.paths, contains('/v1/series/batch'));
    });

    test('the library snapshot', () async {
      await http.runWithClient(
        () => SnapshotService(auth: _Auth()).fetchSnapshot(sortBy: 'recent'),
        () => ok,
      );
      expect(limiter.paths, ['/v1/my/library']);
    });

    test('the profile fetch', () async {
      await http.runWithClient(
        () => AuthNetworkClient().fetchProfile((request) => request('tok')),
        () => MockClient((_) async => http.Response('{"sub": "u"}', 200)),
      );
      expect(limiter.paths, contains('/v1/my/profile'));
    });

    test('the backend health probe', () async {
      final health = BackendHealthService(client: ok);
      await health.checkNow();
      health.dispose();
      expect(limiter.paths, ['/v1']);
    });
  });

  test('a burst of ApiClient requests is paced, not sent at once', () async {
    final time = FakeTime();
    ApiRateLimiter.shared = ApiRateLimiter(now: time.clock, delay: time.delay);
    final sent = <Duration>[];
    final client = ApiClient(
      client: MockClient((_) async {
        sent.add(time.now);
        return http.Response('{}', 200);
      }),
    );

    for (var i = 0; i < 6; i++) {
      client.send(api, operation: 'fetch');
    }
    await time.advance(const Duration(seconds: 1));

    expect(sent, [
      ...List.filled(ApiRateLimiter.burst, Duration.zero),
      ApiRateLimiter.interval,
      ApiRateLimiter.interval * 2,
    ]);
  });
}
