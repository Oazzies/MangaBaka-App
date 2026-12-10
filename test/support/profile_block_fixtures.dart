/// Block shapes copied from live public profiles (jippi, Simia, Asta; 2026-12-08) and the spec.
library;

import 'activity_fixtures.dart';
import 'fixtures.dart';

abstract final class ProfileBlockFixtures {
  static Map<String, dynamic> block(
    String key, {
    String id = 'b',
    int version = 1,
    Object? config = const <String, dynamic>{},
    Object? data,
    String state = 'ready',
    String? stateDescription,
  }) => {
    'id': id,
    'key': key,
    'version': version,
    'state': state,
    'state_description': stateDescription,
    'config': config,
    'data': data,
  };

  static Map<String, dynamic> stats({String id = 'stats'}) => block(
    'stats_overview',
    id: id,
    data: {
      'total_series': 513,
      'total_chapters_read': 8902.5,
      'total_volumes_read': 854,
      'total_rereads': 1,
      'mean_score': 76.8,
      'score_std_dev': 13.94,
      'completion_rate': 4.7,
      'finished_rate': 52.2,
      'library_age_days': 477,
      'started_entries': 205,
      'finished_entries': 28,
    },
  );

  static Map<String, dynamic> heatmap({
    String id = 'heatmap',
    List<Map<String, dynamic>>? days,
  }) => block(
    'activity_heatmap',
    id: id,
    data: {
      'days':
          days ??
          [
            {'date': '2026-11-30', 'count': 4},
            {'date': '2026-12-01', 'count': 3},
            {'date': '2026-12-06', 'count': 10},
            {'date': '2026-12-07', 'count': 1},
          ],
    },
  );

  static Map<String, dynamic> libraryEntry(int i, {String state = 'reading'}) =>
      {
        'entry': {
          'rating': i.isEven ? 100 : null,
          'state': state,
          'priority': 20,
          'number_of_rereads': null,
          'progress_chapter': 17,
          'progress_volume': 2,
          'start_date': null,
          'finish_date': null,
          'id': 17534 + i,
          'series_id': 1000 + i,
          'user_id': 'EyZuL3hEV0fn0qxm5FFKAEgF1iA14txm',
        },
        'lists': [
          {'id': 3, 'name': 'Physical', 'is_private': false},
        ],
        'series': Fixtures.seriesJson(i),
      };

  static Map<String, dynamic> libraryRow({
    String id = 'row',
    Map<String, dynamic> config = const {'sort_by': 'my_rating_desc'},
    int count = 6,
  }) => block(
    'library_row',
    id: id,
    version: 2,
    config: config,
    data: {
      'entries': [for (var i = 0; i < count; i++) libraryEntry(i)],
    },
  );

  /// A ready text block sends `data: []` live, not the `{}` the spec describes.
  static Map<String, dynamic> text({
    String id = 'text',
    String title = 'My stacks',
    String body = "I haven't made a whole lot of them yet",
  }) => block(
    'text',
    id: id,
    config: {'title': title, 'body': body},
    data: <dynamic>[],
  );

  static Map<String, dynamic> stack({
    String id = 'stack',
    Map<String, dynamic> config = const {
      'stack_id': 1,
      'layout': 'row',
      'numbered': false,
      'show_description': true,
      'title': 'My favorite isekais',
    },
    int count = 5,
    bool spoiler = false,
  }) => block(
    'stack',
    id: id,
    config: config,
    data: {
      'stack': {
        'id': 1,
        'title': 'Trashikais',
        'canonical_url': 'https://mangabaka.org/stacks/1-trashikais',
        'content_rating': 'suggestive',
        'is_spoiler': spoiler,
        'entry_count': 12,
        'description': 'A (almost) perfect collection of isekai series',
      },
      'entries': [
        for (var i = 0; i < count; i++)
          {
            'rank': i + 1,
            'note': i == 0 ? 'Crap title, amazing world building' : null,
            'series': Fixtures.seriesJson(i + 3),
            'library': null,
          },
      ],
    },
  );

  static Map<String, dynamic> activityFeed({
    String id = 'feed',
    Map<String, dynamic> config = const {'layout': 'rail'},
    int count = 4,
  }) => block(
    'activity_feed',
    id: id,
    config: config,
    data: {
      'cards': [
        for (var i = 0; i < count; i++)
          ActivityFixtures.seriesCard(6000 + i, title: 'Feed Series $i'),
      ],
    },
  );

  static Map<String, dynamic> split(
    List<Map<String, dynamic>?> columns, {
    String id = 'split',
  }) => block(
    'split',
    id: id,
    config: {
      'columns': [
        for (final c in columns)
          if (c != null)
            {
              'id': c['id'],
              'key': c['key'],
              'version': c['version'],
              'config': c['config'],
            },
      ],
    },
    data: {'columns': columns},
  );

  static Map<String, dynamic> unready(
    String key, {
    String id = 'unready',
    String state = 'insufficient_data',
    String description = 'Add a few more series to show this.',
  }) => block(
    key,
    id: id,
    state: state,
    stateDescription: description,
    config: key == 'text' ? {'title': 'Hello', 'body': ''} : const {},
  );

  /// The jippi layout, plus the block kinds his page lacks.
  static List<Map<String, dynamic>> all() => [
    split([stats(), heatmap()], id: 'split-1'),
    activityFeed(),
    split([
      libraryRow(id: 'row-1'),
      libraryRow(id: 'row-2', config: const {'sort_by': 'updated_at_desc'}),
    ], id: 'split-2'),
    text(),
    stack(),
    {
      ...block('guestbook', id: 'future'),
      'data': {'n': 1},
    },
  ];

  /// `GET /v2/my/profile/blocks`: your page with one block visitors do not see yet.
  static Map<String, dynamic> myBlocksResponse() => {
    'status': 200,
    'data': {
      'layout_mode': 'custom',
      'blocks': [...all(), unready('library_row', id: 'row-empty')],
      'layout': [
        for (final b in all())
          {
            'id': b['id'],
            'key': b['key'],
            'version': b['version'],
            'config': b['config'],
          },
      ],
      'catalog': [
        {
          'key': 'text',
          'version': 1,
          'config_schema': {'type': 'object'},
        },
      ],
    },
  };
}
