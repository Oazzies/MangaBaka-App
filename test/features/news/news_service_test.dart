import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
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

    test('getCachedNews returns empty list if no cache', () async {
      SharedPreferences.setMockInitialValues({});

      final service = NewsService();
      final news = await service.getCachedNews();

      expect(news, isEmpty);
    });
  });
}
