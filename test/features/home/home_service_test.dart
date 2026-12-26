import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _StaleSession extends Fake
    with ChangeNotifier
    implements ProfileAuthService {
  @override
  bool get isLoggedIn => true;

  @override
  Future<String> getValidAccessToken() async => throw Exception('offline');
}

void main() {
  late List<Uri> asked;
  late Map<String, Object?> answers;

  HomeService service() => HomeService(
    client: MockClient((request) async {
      asked.add(request.url);
      final answer = answers.entries
          .where((a) => request.url.path.endsWith(a.key))
          .firstOrNull;
      return answer == null
          ? http.Response('{}', 404)
          : http.Response.bytes(utf8.encode(jsonEncode(answer.value)), 200);
    }),
  );

  Uri sent(String path) => asked.firstWhere((u) => u.path.endsWith(path));

  setUp(() async {
    asked = [];
    answers = {};
    await setUpEnvironment(const Environment());
  });
  tearDown(tearDownEnvironment);

  group('the full For You list', () {
    Map<String, dynamic> row(int id) => {...Fixtures.seriesJson(id), 'id': id};

    setUp(() {
      answers = {
        '/recommendations': {
          'results': [row(1), row(2), row(3)],
          'pagination': {'count': 80, 'next': 'x'},
        },
        '/series/batch': {
          'data': [row(3), row(1), row(2)],
        },
      };
    });

    test(
      'keeps the recommended order and pages on what was received',
      () async {
        await SettingsManager().dismissRecommendation('2');
        final page = await service().searchForYou(
          'isekai',
          type: 'manga',
          extraParams: {'page': 2, 'limit': 20},
        );
        expect(page.series.map((s) => s.id), ['1', '3']);
        expect(page.receivedCount, 3, reason: 'a dismissed one still counts');
        final query = sent('/recommendations').queryParametersAll;
        expect(query['q'], ['isekai']);
        expect(query['type'], ['manga']);
        expect(query['page'], ['2']);
        expect(sent('/series/batch').queryParametersAll['id'], ['1', '3']);
      },
    );

    test('a rating filter narrows the preference, never widens it', () async {
      await SettingsManager().setContentPreferences(['safe', 'suggestive']);
      await service().searchForYou(
        '',
        extraParams: {
          'page': 1,
          'content_rating': ['suggestive', 'erotica'],
        },
      );
      expect(sent('/recommendations').queryParametersAll['content_rating'], [
        'suggestive',
      ]);
    });

    test('a failure reaches the list, which offers a retry', () async {
      answers = {};
      await expectLater(service().searchForYou(''), throwsA(anything));
    });
  });

  test("a publisher's covers are its most popular series", () async {
    answers = {
      '/series/search': {
        'data': [Fixtures.seriesJson(1)],
      },
    };
    expect(await service().fetchPublisherCovers('35'), hasLength(1));
    final query = sent('/series/search').queryParameters;
    expect(query['publisher_id'], '35');
    expect(query['sort_by'], 'popularity_asc');
    expect(query['limit'], '4');
  });

  test('a rail that failed is told apart from an empty one', () async {
    expect(await service().fetchRising(), isNull);
    answers = {
      '/series/discover/rising': {'data': []},
    };
    expect(await service().fetchRising(), isEmpty);
  });

  test('a session that cannot be renewed offline is no empty answer', () async {
    getIt<ProfileAuthService>().dispose();
    getIt.unregister<ProfileAuthService>();
    getIt.registerSingleton<ProfileAuthService>(_StaleSession());
    expect(await service().fetchTopGenreRails(), isNull);
    expect(await service().fetchForYou(), isNull);
  });

  test('a page of releases says how many there are', () async {
    answers = {
      '/works/upcoming': {'data': [], 'total': 223},
    };
    final page = await service().fetchUpcomingPage(1, days: 30);
    expect(page.total, 223);
    expect(sent('/works/upcoming').queryParameters['days'], '30');
  });
}
