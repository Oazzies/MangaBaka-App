import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

import '../../support/fixtures.dart';

void main() {
  final requests = <Uri>[];

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Map<String, dynamic> found(List<Map<String, dynamic>> series) => {
    'status': 200,
    'data': {'series': series, 'source_response': null},
  };

  Map<String, dynamic> seriesJson({String rating = 'safe'}) => {
    ...Fixtures.seriesJson(0),
    'id': 377,
    'content_rating': rating,
  };

  SourceLookupService service(
    Future<http.Response> Function(http.Request request) handler, {
    List<String> prefs = const [],
  }) {
    final client = MockClient((request) {
      requests.add(request.url);
      return handler(request);
    });
    return SourceLookupService(
      api: ApiClient(client: client, maxRateLimitRetries: 0),
      kitsuApi: ApiClient(client: client, maxRateLimitRetries: 0),
      contentPreferences: () => prefs,
    );
  }

  Future<SourceLookupFailure?> failureOf(Future<Object?> future) async {
    try {
      await future;
      return null;
    } on SourceLookupException catch (e) {
      return e.failure;
    }
  }

  setUp(requests.clear);

  test('asks the source endpoint for the id and returns its series', () async {
    final lookup = service((_) async => json(found([seriesJson()])));

    final series = await lookup.resolve(
      const SourceLink(SeriesSource.anilist, '30013'),
    );

    expect(series.id, '377');
    expect(requests.single.path, '/v1/source/anilist/30013');
    expect(requests.single.host, 'api.mangabaka.org');
  });

  test('uses each source path segment', () async {
    final lookup = service((_) async => json(found([seriesJson()])));
    for (final source in SeriesSource.values) {
      await lookup.resolve(SourceLink(source, '7'));
    }
    expect(requests.map((u) => u.path), [
      '/v1/source/anilist/7',
      '/v1/source/my-anime-list/7',
      '/v1/source/manga-updates/7',
      '/v1/source/kitsu/7',
      '/v1/source/anime-planet/7',
    ]);
  });

  test('an empty series list is not found', () async {
    final lookup = service((_) async => json(found([])));
    expect(
      await failureOf(
        lookup.resolve(const SourceLink(SeriesSource.anilist, '1')),
      ),
      SourceLookupFailure.notFound,
    );
  });

  test('a 404 is not found', () async {
    final lookup = service(
      (_) async => json({'status': 404, 'message': 'NOT_FOUND'}, 404),
    );
    expect(
      await failureOf(
        lookup.resolve(const SourceLink(SeriesSource.myAnimeList, '0')),
      ),
      SourceLookupFailure.notFound,
    );
  });

  test('a legacy MangaUpdates id fails without a request', () async {
    final lookup = service((_) async => json(found([seriesJson()])));
    expect(
      await failureOf(
        lookup.resolve(
          const SourceLink(SeriesSource.mangaUpdates, '33', legacyId: true),
        ),
      ),
      SourceLookupFailure.legacyLink,
    );
    expect(requests, isEmpty);
  });

  test('a Kitsu slug resolves to its id through Kitsu first', () async {
    final lookup = service((request) async {
      if (request.url.host == 'kitsu.app') {
        return json({
          'data': [
            {
              'id': '38',
              'type': 'manga',
              'attributes': {'slug': 'one-piece'},
            },
          ],
        });
      }
      return json(found([seriesJson()]));
    });

    final series = await lookup.resolve(
      const SourceLink(SeriesSource.kitsu, 'one-piece'),
    );

    expect(series.id, '377');
    expect(requests.first.path, '/api/edge/manga');
    expect(requests.first.queryParameters['filter[slug]'], 'one-piece');
    expect(requests.last.path, '/v1/source/kitsu/38');
  });

  test('an unknown Kitsu slug is not found', () async {
    final lookup = service((_) async => json({'data': []}));
    expect(
      await failureOf(
        lookup.resolve(const SourceLink(SeriesSource.kitsu, 'nope')),
      ),
      SourceLookupFailure.notFound,
    );
    expect(requests, hasLength(1));
  });

  test('a series outside the content preferences is filtered', () async {
    final lookup = service(
      (_) async => json(found([seriesJson(rating: 'erotica')])),
      prefs: const ['safe', 'suggestive'],
    );
    expect(
      await failureOf(
        lookup.resolve(const SourceLink(SeriesSource.anilist, '5')),
      ),
      SourceLookupFailure.filtered,
    );
  });

  test('a series inside the content preferences resolves', () async {
    final lookup = service(
      (_) async => json(found([seriesJson(rating: 'Suggestive')])),
      prefs: const ['safe', 'suggestive'],
    );
    final series = await lookup.resolve(
      const SourceLink(SeriesSource.anilist, '5'),
    );
    expect(series.id, '377');
  });

  test('a resolved link is answered from memory the second time', () async {
    final lookup = service((_) async => json(found([seriesJson()])));
    const link = SourceLink(SeriesSource.anilist, '30013');

    await Future.wait([lookup.resolve(link), lookup.resolve(link)]);
    await lookup.resolve(link);

    expect(requests, hasLength(1));
  });

  test('a failure is not remembered', () async {
    var calls = 0;
    final lookup = service((_) async {
      calls++;
      return calls == 1 ? json(found([])) : json(found([seriesJson()]));
    });
    const link = SourceLink(SeriesSource.anilist, '30013');

    expect(await failureOf(lookup.resolve(link)), SourceLookupFailure.notFound);
    expect((await lookup.resolve(link)).id, '377');
  });

  test('a server error stays an ApiException', () async {
    final lookup = service((_) async => json({'status': 500}, 500));
    expect(
      lookup.resolve(const SourceLink(SeriesSource.anilist, '30013')),
      throwsA(isA<ApiException>()),
    );
  });

  test('every failure names a localized message', () {
    expect(
      {for (final f in SourceLookupFailure.values) f: f.messageKey},
      {
        SourceLookupFailure.notFound: 'source_link_not_found',
        SourceLookupFailure.legacyLink: 'source_link_legacy',
        SourceLookupFailure.filtered: 'error_content_filtered',
      },
    );
  });
}
