import 'fixtures.dart';

class UpcomingFixtures {
  UpcomingFixtures._();

  static const _count = 40;

  static const _publishers = [
    'Yen Press',
    'Seven Seas Entertainment, Imprint Of A Much Longer Name',
    'Viz',
  ];

  static (int, Object?)? respond(Uri uri) {
    if (uri.path.endsWith('/works/upcoming')) {
      final first = (uri.queryParameters['page'] ?? '1') == '1';
      return (200, {'data': first ? _works : [], 'total': _count});
    }
    if (uri.path.endsWith('/v2/series/batch')) {
      final ids = uri.queryParametersAll['id'] ?? const [];
      return (200, {'data': ids.map(_series).toList()});
    }
    return null;
  }

  /// The lean shape `/v2/series/batch` gives, without a cover: tests have no network images.
  static Map<String, dynamic> _series(String id) {
    final full = Fixtures.seriesJson(int.parse(id) - 1000);
    return {
      'id': int.parse(id),
      'type': full['type'],
      'content_rating': full['content_rating'],
      'titles': [
        {'language': 'en', 'title': full['title']},
      ],
      'popularity': {
        'global': {'current': int.parse(id)},
      },
    };
  }

  static final _works = [for (var i = 0; i < _count; i++) _work(i)];

  /// Several share a release date, so grouping is hit.
  static Map<String, dynamic> _work(int i) {
    final today = DateTime.now();
    final date = DateTime(today.year, today.month, today.day + i ~/ 3);
    return {
      'id': 'w$i',
      'series_id': 1000 + i,
      'sub_title': i % 4 == 0
          ? 'A Special Deluxe Collector\'s Edition Volume With An Extremely '
                'Long Subtitle That Never Seems To End'
          : 'Volume ${i + 1}',
      'count_type': i.isEven ? 'volume' : 'chapter',
      'release_date': date.toIso8601String().substring(0, 10),
      'sequence_string': '${i + 1}',
      'pages': 200 + i,
      'collections': [
        {
          'title': Fixtures.seriesJson(i)['title'],
          'medium': i % 5 == 0 ? 'digital' : 'paperback',
          'publisher': {'name': _publishers[i % _publishers.length]},
          'edition': {'name': i % 7 == 0 ? 'Deluxe' : 'Standard Edition'},
        },
      ],
      if (i.isEven)
        'price': [
          {'value': 12.99 + i, 'iso_code': 'usd'},
        ],
    };
  }
}
