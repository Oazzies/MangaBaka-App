import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/activity_fixtures.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  bool signedIn = true;

  @override
  bool get isLoggedIn => signedIn;

  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('tok');
}

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;
  late _Auth auth;
  late ActivityService service;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    auth = _Auth();
    requests = [];
    handler = (r) =>
        json(ActivityFixtures.page(r.url.queryParameters['cursor']));
    service = ActivityService(
      client: MockClient((r) async {
        requests.add(r);
        return handler(r);
      }),
      auth: auth,
    );
  });

  tearDown(resetServiceLocator);

  test('mine reads the owner feed with a bearer token', () async {
    final page = await service.mine(limit: 12);
    final request = requests.single;
    expect(request.url.path, '/v2/my/activity');
    expect(request.url.queryParameters['limit'], '12');
    expect(request.url.queryParameters.containsKey('cursor'), isFalse);
    expect(request.headers['Authorization'], 'Bearer tok');
    expect(page.cards.first, isA<ActivityBulkCard>());
    expect(page.cards, hasLength(13));
    expect(page.cursor, 'c2');
    expect(page.hasMore, isTrue);
  });

  test('a cursor goes out with the same window and filters', () async {
    const query = ActivityQuery(
      window: ActivityWindow.threeHours,
      notContentRatings: ['erotica', 'pornographic'],
    );
    await service.mine(query: query);
    final last = await service.mine(query: query, cursor: 'c2');
    final first = requests[0].url;
    final second = requests[1].url;
    expect(second.queryParameters['cursor'], 'c2');
    for (final url in [first, second]) {
      expect(url.queryParameters['window'], '3h');
      expect(url.queryParametersAll['not_content_rating'], [
        'erotica',
        'pornographic',
      ]);
      expect(url.queryParameters['limit'], '30');
    }
    expect(last.hasMore, isFalse);
    expect(last.cursor, isNull);
  });

  test('forUser reads the public feed without a token', () async {
    await service.forUser('jippi taro', limit: 5);
    final request = requests.single;
    expect(request.url.path, '/v2/users/jippi%20taro/activity');
    expect(request.url.queryParameters['limit'], '5');
    expect(request.headers.containsKey('Authorization'), isFalse);
  });

  test('limit is clamped to what the API accepts', () async {
    await service.forUser('jippi', limit: 99);
    expect(requests.single.url.queryParameters['limit'], '30');
  });

  test('a refused owner request surfaces its status', () async {
    handler = (_) => json({'status': 400, 'message': 'bad cursor'}, 400);
    await expectLater(
      service.mine(cursor: 'stale'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
    );
  });

  test('a refused public request surfaces its status', () async {
    handler = (_) => json({'status': 404}, 404);
    await expectLater(
      service.forUser('nobody'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );
  });

  test('entry reads one library entry and its dates', () async {
    handler = (_) => json(ActivityFixtures.entry(finished: null));
    final entry = await service.entry(920);
    expect(requests.single.url.path, '/v1/my/library/920');
    expect(requests.single.headers['Authorization'], 'Bearer tok');
    expect(entry.startDate, '2024-03-03');
    expect(entry.finishDate, isNull);
  });

  test('signed out, the owner feed sends nothing', () async {
    auth.signedIn = false;
    await expectLater(service.mine(), throwsA(isA<SessionExpiredException>()));
    await expectLater(
      service.entry(920),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(requests, isEmpty);
  });
}
