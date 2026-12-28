import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

Map<String, dynamic> _article({
  Object? type = 'default',
  String? sourceName = 'ann',
  String publishedAt = '2026-12-26T00:00:00.000Z',
  List<int> about = const [],
  List<int> series = const [],
}) => {
  'id': 1,
  'title': 'Test News',
  'url': 'https://example.test',
  'author': null,
  'source_name': ?sourceName,
  'type': ?type,
  'published_at': publishedAt,
  'about_series': about,
  'series': [
    for (final id in series) {'id': id, 'title': 'Series $id'},
  ],
};

void main() {
  test('names the source and copes with a missing author', () {
    final news = News.fromJson(_article());

    expect(news.id, '1');
    expect(news.title, 'Test News');
    expect(news.source, 'Anime News Network');
    expect(news.author, '');
  });

  test('a missing source stays empty', () {
    expect(News.fromJson(_article(sourceName: null)).source, '');
  });

  test('reads the kind, and takes one it does not know for news', () {
    NewsKind kindOf(Object? type) => News.fromJson(_article(type: type)).kind;

    expect(kindOf('review'), NewsKind.review);
    expect(kindOf('releases'), NewsKind.releases);
    expect(kindOf('default'), NewsKind.news);
    expect(kindOf('interview'), NewsKind.news);
    expect(kindOf(null), NewsKind.news);
  });

  test('puts the series an article is about before the ones it mentions', () {
    final news = News.fromJson(
      _article(about: [30, 40], series: [10, 30, 20, 40]),
    );
    expect(news.series.map((s) => s.id), ['30', '40', '10', '20']);
  });

  test('the day is the one published, in any time zone', () {
    expect(News.fromJson(_article()).day, DateTime(2026, 12, 26));
    expect(
      News.fromJson(_article(publishedAt: '2021-01-01')).day,
      DateTime(2021),
    );
    expect(News.fromJson(_article(publishedAt: '')).day, isNull);
  });
}
