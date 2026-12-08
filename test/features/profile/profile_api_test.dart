import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/profile_block_fixtures.dart';
import '../../support/profile_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;
  late ProfileApi api;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    requests = [];
    handler = (_) => json(myProfileResponse());
    api = ProfileApi(
      auth: FakeAuth(signedIn: true),
      client: MockClient((r) async {
        requests.add(r);
        return handler(r);
      }),
    );
  });

  tearDown(resetServiceLocator);

  group('fetchMine', () {
    test('reads /v2/my/profile with the bearer token', () async {
      handler = (_) => json(myProfileResponse(banner: seriesBannerJson()));
      final details = await api.fetchMine();
      expect(requests.single.url.toString(), endsWith('/v2/my/profile'));
      expect(requests.single.headers['Authorization'], 'Bearer token');
      expect(details.banner!.source, ProfileBannerSource.series);
      expect(details.bio, startsWith('Hello!'));
    });

    test('a refusal keeps the API code and message', () async {
      handler = (_) => json({'status': 500, 'message': 'Boom'}, 500);
      await expectLater(
        api.fetchMine(),
        throwsA(
          isA<ServerApiException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having((e) => e.serverMessage, 'serverMessage', 'Boom'),
        ),
      );
    });
  });

  group('fetchMyBlocks', () {
    test('reads your blocks with the token and content preferences', () async {
      await SettingsManager().setContentPreferences(['safe']);
      handler = (_) => json(ProfileBlockFixtures.myBlocksResponse());
      final mine = await api.fetchMyBlocks();
      final request = requests.single;
      expect(request.url.path, '/v2/my/profile/blocks');
      expect(request.url.queryParametersAll['content_rating'], ['safe']);
      expect(request.headers['Authorization'], 'Bearer token');
      expect(mine.blocks.last.isReady, isFalse);
      expect(mine.catalog.single.key, 'text');
    });

    test('a refusal is a ServerApiException', () async {
      handler = (_) => json({'status': 403, 'message': 'Missing scope'}, 403);
      await expectLater(
        api.fetchMyBlocks(),
        throwsA(
          isA<ServerApiException>().having(
            (e) => e.isMissingScope,
            'scope',
            isTrue,
          ),
        ),
      );
    });
  });

  group('fetchPublic', () {
    test('sends the content preferences and no token', () async {
      await SettingsManager().setContentPreferences(['safe', 'suggestive']);
      handler = (_) => json(publicProfileResponse());
      final profile = await api.fetchPublic('Jippi');
      final url = requests.single.url;
      expect(url.path, '/v2/users/Jippi/profile');
      expect(url.queryParametersAll['content_rating'], ['safe', 'suggestive']);
      expect(requests.single.headers.containsKey('Authorization'), isFalse);
      expect(profile.user.username, 'Jippi');
      expect(profile.blocks, hasLength(2));
    });

    test('an unknown user is a not-found ServerApiException', () async {
      handler = (_) => json({'status': 404, 'message': 'User not found'}, 404);
      await expectLater(
        api.fetchPublic('nobody'),
        throwsA(
          isA<ServerApiException>()
              .having((e) => e.isNotFound, 'isNotFound', isTrue)
              .having((e) => e.serverMessage, 'msg', 'User not found'),
        ),
      );
    });

    test('escapes the username into one path segment', () async {
      handler = (_) => json(publicProfileResponse());
      await api.fetchPublic('a/b c');
      expect(requests.single.url.pathSegments, [
        'v2',
        'users',
        'a/b c',
        'profile',
      ]);
    });
  });

  group('badges', () {
    test('nothing earned asks nothing', () async {
      expect(await api.resolveBadges(const []), isEmpty);
      expect(requests, isEmpty);
    });

    test('the public catalog is fetched once and matched', () async {
      handler = (_) => json(badgeCatalogResponse());
      final earned = EarnedBadge.listFromJson(earnedBadgesJson());
      final first = await api.resolveBadges(earned);
      final second = await api.resolveBadges(earned);
      expect(first, hasLength(2));
      expect(second, hasLength(2));
      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/v2/badges');
      expect(requests.single.headers.containsKey('Authorization'), isFalse);
    });

    test('a failed catalog is retried on the next call', () async {
      handler = (_) => json({'status': 500}, 500);
      final earned = EarnedBadge.listFromJson(earnedBadgesJson());
      await expectLater(api.resolveBadges(earned), throwsA(anything));
      handler = (_) => json(badgeCatalogResponse());
      expect(await api.resolveBadges(earned), hasLength(2));
    });
  });
}
