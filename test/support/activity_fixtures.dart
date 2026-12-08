abstract final class ActivityFixtures {
  static Map<String, dynamic> series(int id, {String title = 'Vagabond'}) => {
    'id': id,
    'state': 'active',
    'type': 'manga',
    'content_rating': 'safe',
    'cover': {
      'raw': 'https://example.test/raw/$id',
      'x150': 'https://example.test/x150/$id',
      'x250': 'https://example.test/x250/$id',
      'x350': 'https://example.test/x350/$id',
    },
    'titles': [
      {
        'language': 'en',
        'traits': ['official'],
        'title': title,
        'is_primary': true,
      },
    ],
  };

  static Map<String, dynamic> seriesCard(
    int id, {
    String title = 'Vagabond',
    String started = '2026-11-17T12:19:00.000Z',
    String ended = '2026-11-17T17:27:00.000Z',
    Map<String, dynamic>? state = const {'from': 'reading', 'to': 'completed'},
    Map<String, dynamic>? rating = const {'from': 75, 'to': 80},
    Map<String, dynamic>? progress = const {
      'chapter': {'from': 94, 'to': 189},
      'volume': null,
    },
    int updates = 11,
  }) => {
    'kind': 'series',
    'id': '3h:s:$id',
    'series': series(id, title: title),
    'started_at': started,
    'ended_at': ended,
    'update_count': updates,
    'state': state,
    'rating': rating,
    'progress': progress,
  };

  static Map<String, dynamic> bulkCard({
    String action = 'added',
    int count = 412,
  }) => {
    'kind': 'bulk',
    'id': '3h:b:997170:$action',
    'update_count': count,
    'action': action,
    'series_count': count,
    'started_at': '2026-11-16T09:02:11.000Z',
    'ended_at': '2026-11-16T09:04:40.000Z',
  };

  /// Two pages: the first ends with cursor `c2`, the second has no more.
  static Map<String, dynamic> page(String? cursor) {
    final second = cursor == 'c2';
    final base = second ? 40 : 0;
    return {
      'status': 200,
      'pagination': {
        'limit': 30,
        'cursor': second ? null : 'c2',
        'more': !second,
      },
      'data': [
        if (!second) bulkCard(),
        for (var i = 0; i < 12; i++)
          seriesCard(
            1000 + base + i,
            title: 'Activity Series ${base + i}',
            state: i % 3 == 0 ? const {'from': null, 'to': 'reading'} : null,
          ),
      ],
    };
  }
}
