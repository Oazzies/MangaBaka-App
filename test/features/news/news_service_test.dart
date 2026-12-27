import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/series/models/series_titles.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

void main() {
  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
  });

  group('NewsService', () {
    test('getCachedNews returns entries from SharedPreferences', () async {
      final newsData = {
        'data': [
          {
            'id': '1',
            'title': 'Test Title',
            'url': 'http://test.com',
            'author': 'Author',
            'source_name': 'ann',
            'published_at': '2021-01-01',
            'series': [],
          }
        ]
      };
      
      SharedPreferences.setMockInitialValues({
        'mangabaka_app_news_cache': jsonEncode(newsData),
      });

      final service = NewsService();
      final news = await service.getCachedNews();

      expect(news.length, 1);
      expect(news[0].title, 'Test Title');
    });

    test('a series goes by the name the app already knows', () async {
      SharedPreferences.setMockInitialValues({});
      SeriesTitles.remember(
        '7',
        SeriesTitles.stored(main: 'Detective Conan', native: '名探偵コナン'),
      );
      addTearDown(SeriesTitles.clearRemembered);
      final service = NewsService(
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'data': [
                  {
                    'id': 'a',
                    'title': 'Two series',
                    'published_at': '2026-12-26',
                    'series': [
                      for (final (id, title) in [(7, 'Case Closed'), (8, 'New')])
                        {
                          'id': id,
                          'original_language': 'ja',
                          'titles': [
                            {
                              'language': 'en',
                              'traits': ['official'],
                              'title': title,
                              'is_primary': true,
                            },
                          ],
                        },
                    ],
                  },
                ],
              }),
            ),
            200,
          ),
        ),
      );

      final news = await service.fetchNews();
      expect(
        [for (final s in news.single.series) s.title],
        ['Detective Conan', 'New'],
      );
    });

    test('a fetch while another is running still gets its page', () async {
      SharedPreferences.setMockInitialValues({});
      final service = NewsService(
        client: MockClient((request) async {
          final page = request.url.queryParameters['page'];
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'p$page',
                  'title': 'Page $page',
                  'url': 'https://example.test',
                  'author': '',
                  'source_name': 'ann',
                  'published_at': '2021-01-01',
                  'series': [],
                },
              ],
            }),
            200,
          );
        }),
      );

      final both = await Future.wait([
        service.fetchNews(page: 1),
        service.fetchNews(page: 2),
      ]);

      expect(both.map((p) => p.single.id), ['p1', 'p2']);
    });

    test('the first page asked for twice at once is one request', () async {
      SharedPreferences.setMockInitialValues({});
      var requests = 0;
      final service = NewsService(
        client: MockClient((_) async {
          requests++;
          return http.Response(jsonEncode({'data': []}), 200);
        }),
      );
      await Future.wait([
        service.fetchNews(limit: 20),
        service.fetchNews(limit: 20),
      ]);
      expect(requests, 1);

      await service.fetchNews(limit: 20);
      expect(requests, 2, reason: 'a later refresh asks again');
    });

    test('asks for the articles about a series, of one kind if given', () async {
      SharedPreferences.setMockInitialValues({});
      final asked = <Uri>[];
      final service = NewsService(
        client: MockClient((request) async {
          asked.add(request.url);
          return http.Response(jsonEncode({'data': []}), 200);
        }),
      );

      await service.fetchNews(limit: 20);
      await service.fetchNews(page: 2, limit: 5, kind: NewsKind.releases);

      expect(asked.first.path, '/v2/news');
      expect(asked.first.queryParameters, {
        'page': '1',
        'limit': '20',
        'relevance': 'about',
      });
      expect(asked.last.queryParameters, {
        'page': '2',
        'limit': '5',
        'relevance': 'about',
        'type': 'releases',
      });
    });

    test('only the first page of all kinds is remembered', () async {
      SharedPreferences.setMockInitialValues({});
      final service = NewsService(
        client: MockClient((request) async {
          final type = request.url.queryParameters['type'] ?? 'all';
          return http.Response(
            jsonEncode({
              'data': [
                {'id': type, 'title': type, 'series': []},
              ],
            }),
            200,
          );
        }),
      );

      await service.fetchNews();
      await service.fetchNews(kind: NewsKind.review);

      expect((await service.getCachedNews()).single.id, 'all');
    });

    test('getCachedNews returns empty list if no cache', () async {
      SharedPreferences.setMockInitialValues({});

      final service = NewsService();
      final news = await service.getCachedNews();

      expect(news, isEmpty);
    });
  });
}
