import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import 'fixtures.dart';
import 'test_app.dart';

/// Not in the fixture library, whose ids start at 1000.
Series otherSeries(int i) =>
    Series.fromJson({...Fixtures.seriesJson(i), 'id': 9000 + i});

/// In the fixture library.
Series ownedSeries(int i) => Series.fromJson(Fixtures.seriesJson(i));

News screenNews(
  String title, {
  NewsKind kind = NewsKind.news,
  DateTime? day,
  List<Series> series = const [],
}) => News(
  id: title,
  title: title,
  url: 'https://example.test/$title',
  author: 'Anita Tai',
  source: 'Anime News Network',
  publishedAt: (day ?? DateTime.now()).toIso8601String(),
  kind: kind,
  series: series,
);

class FakeNewsPages extends Fake implements NewsService {
  List<News> articles = [];

  /// Full pages of other news before [older], when set.
  int pagesBefore = 0;
  List<News> older = [];
  bool fail = false;
  final asked = <int>[];
  static final error = ApiException(
    message: 'Internal Server Error',
    statusCode: 500,
  );

  @override
  Future<List<News>> getCachedNews() async => const [];

  @override
  Future<List<News>> fetchNews({
    int page = 1,
    int limit = 10,
    NewsKind? kind,
  }) async {
    asked.add(page);
    if (fail) throw error;
    if (page <= pagesBefore) {
      return [
        if (page == 1) ...articles,
        for (var i = 0; i < limit; i++) screenNews('Other $page-$i'),
      ];
    }
    if (pagesBefore > 0) return page == pagesBefore + 1 ? older : const [];
    if (page > 1) return const [];
    return [
      for (final n in articles)
        if (kind == null || n.kind == kind) n,
    ];
  }

  @override
  void dispose() {}
}

Future<void> openNews(
  WidgetTester tester, {
  Size size = const Size(412, 915),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: NewsScreen()));
  await settle(tester);
}
