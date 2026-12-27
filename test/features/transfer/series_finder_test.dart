import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/series_finder.dart';

void main() {
  late Uri asked;
  SeriesFinder finder(Object? body, [int status = 200]) => SeriesFinder(
    api: ApiClient(
      client: MockClient((request) async {
        asked = request.url;
        return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
      }),
      delay: (_) async {},
    ),
  );

  test('asks for the id of a tracker', () async {
    final found = await finder({
      'data': {
        'series': [
          {'id': 5, 'state': 'merged', 'title': 'Old'},
          {'id': 6, 'state': 'active', 'title': 'New'},
        ],
      },
    }).bySource(TrackerSite.myAnimeList, '2');
    expect(asked.path, '/v1/source/my-anime-list/2');
    expect(found.single.id, '6');
  });

  test('an id nobody knows is no failure', () async {
    for (final status in [400, 404]) {
      expect(
        await finder({
          'status': status,
        }, status).bySource(TrackerSite.kitsu, 'x'),
        isEmpty,
      );
    }
  });

  test('a server that is down is one', () {
    expect(
      finder({}, 502).bySource(TrackerSite.kitsu, '1'),
      throwsA(isA<AppException>()),
    );
  });

  test('matches a title', () async {
    final found = await finder({
      'data': [
        {
          'id': 1,
          'state': 'active',
          'titles': [
            {'language': 'en', 'title': 'One & Two', 'is_primary': true},
          ],
        },
      ],
    }).byTitle('One & Two');
    expect(asked.path, '/v2/series/match');
    expect(asked.queryParameters['q'], 'One & Two');
    expect(found.single.title, 'One & Two');
  });
}
