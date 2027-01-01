abstract final class ActivityFixtures {
  static Map<String, dynamic> series(
    int id, {
    String title = 'Vagabond',
    String contentRating = 'safe',
  }) => {
    'id': id,
    'state': 'active',
    'type': 'manga',
    'content_rating': contentRating,
    'cover': {'x350': null},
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
    String contentRating = 'safe',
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
    'series': series(id, title: title, contentRating: contentRating),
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
            7000 + base + i,
            title: 'Activity Series ${base + i}',
            state: i % 3 == 0 ? const {'from': null, 'to': 'reading'} : null,
          ),
      ],
    };
  }

  /// A library entry as `/v1/my/library/{series_id}` answers, with its own dates.
  static Map<String, dynamic> entry({
    String? started = '2024-03-03T00:00:00.000Z',
    String? finished = '2026-11-17T00:00:00.000Z',
  }) => {
    'status': 200,
    'data': {
      'id': 1,
      'series_id': 920,
      'user_id': 'u',
      'state': 'completed',
      'start_date': started,
      'finish_date': finished,
    },
  };

  static Map<String, dynamic> _step(
    int id,
    String started, {
    String? ended,
    Map<String, dynamic>? state,
    Map<String, dynamic>? rating,
    (num?, num?)? chapter,
    (num?, num?)? volume,
    int updates = 1,
  }) => {
    ...seriesCard(
      920,
      started: started,
      ended: ended ?? started,
      state: state,
      rating: rating,
      progress: chapter == null && volume == null
          ? null
          : {
              'chapter': chapter == null
                  ? null
                  : {'from': chapter.$1, 'to': chapter.$2},
              'volume': volume == null
                  ? null
                  : {'from': volume.$1, 'to': volume.$2},
            },
      updates: updates,
    ),
    'id': '3h:s:$id',
  };

  /// One series from finished back to added, in two pages like [page].
  static Map<String, dynamic> history(String? cursor) {
    final second = cursor == 'c2';
    return {
      'status': 200,
      'pagination': {
        'limit': 30,
        'cursor': second ? null : 'c2',
        'more': !second,
      },
      'data': second
          ? [
              _step(
                1,
                '2025-09-01T10:00:00.000Z',
                state: const {'from': null, 'to': 'plan_to_read'},
              ),
            ]
          : [
              _step(
                5,
                '2026-11-17T12:19:00.000Z',
                ended: '2026-11-17T17:27:00.000Z',
                state: const {'from': 'reading', 'to': 'completed'},
                rating: const {'from': 75, 'to': 80},
                chapter: (94, 189),
                volume: (11, 21),
                updates: 11,
              ),
              _step(4, '2026-11-12T20:02:00.000Z', updates: 2),
              _step(
                3,
                '2026-10-02T19:40:00.000Z',
                rating: const {'from': null, 'to': 75},
              ),
              _step(
                2,
                '2025-10-05T08:15:00.000Z',
                state: const {'from': 'plan_to_read', 'to': 'reading'},
                chapter: (null, 94),
                updates: 3,
              ),
            ],
    };
  }
}
