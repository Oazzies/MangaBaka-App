import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

void main() {
  test('an oddly typed nested field costs that field, not the series', () {
    final s = Series.fromJson({
      'id': 1,
      'title': 'Odd',
      'source': 'none',
      'published': [],
      'anime': 'yes',
      'links': {'a': 1},
      'relationships': [],
    });
    expect(s.title, 'Odd');
    expect(s.source, isNull);
    expect(s.published, isNull);
    expect(s.links, isEmpty);
  });

  test('a work with v2 string image sizes and a string page count', () {
    final w = SeriesWork.fromJson({
      'id': 9,
      'images': [
        {
          'image': {'x250': 'https://img.test/250.jpg'},
        },
      ],
      'price': ['free'],
      'pages': '120',
    });
    expect(w.imageUrl, 'https://img.test/250.jpg');
    expect(w.pages, 120);
    expect(w.priceString, isNull);
  });

  test('a numeric link id is kept, not skipped', () {
    final link = SeriesLink.fromJson({
      'id': 42,
      'url': 'https://anilist.co/manga/1',
      'name': 'anilist',
      'name_display': 'AniList',
      'type': 'tracker',
    });
    expect(link.id, '42');
  });

  test('a publisher survives odd languages, links and stats', () {
    final p = Publisher.fromJson({
      'id': 35,
      'name': 'Shueisha',
      'languages': 'ja',
      'links': [
        {'type': 1, 'link': 'https://x.test', 'language': null},
        'not a map',
      ],
      'aliases': [
        {'title': 7, 'type': 'native', 'language': 'ja'},
      ],
    });
    expect(p.languages, isEmpty);
    expect(p.links.single.type, '1');
    expect(p.aliases.single.title, '7');

    final stats = PublisherStats.fromJson({'series_count': '12'});
    expect(stats.seriesCount, 12);
    final similar = SimilarPublisher.fromJson({'id': 1, 'hits': '3'});
    expect(similar.hits, 3);
  });
}
