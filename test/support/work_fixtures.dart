/// Shapes from `GET /v1/works/{id}/full` and `GET /v1/editions/{id}`, trimmed from live answers.
abstract final class WorkFixtures {
  static const fullId = '019e2e17-4c57-71eb-9a5d-e248ee29aaa9';
  static const sparseId = '019e2e17-0000-7000-8000-000000000000';
  static const editionId = '019a5f27-bbf6-7000-8000-000000000001';

  static const sparseEditionId = '019dcad4-1223-76ab-abbb-b0d6eb94ecd9';

  /// The standalone edition answer carries no language; the copy inside a collection does.
  static Map<String, dynamic> editionJson() => {
    'id': editionId,
    'name': 'Standard Edition',
    'description': 'Standard',
  };

  static Map<String, dynamic> sparseEditionJson() => {
    'id': sparseEditionId,
    'name': 'Omnibus Edition',
    'description': null,
  };

  static Map<String, dynamic> collectionJson({
    String id = '019e2e03-128e-765f-a2a3-0a93cd9debab',
    int publisherId = 246,
    String publisher = 'Panini Manga México',
    String title = 'Los Diarios de la Boticaria',
  }) => {
    'id': id,
    'series_id': 1002,
    'title': title,
    'language': {'iso': 'es-la', 'language': 'Spanish (Latin America)'},
    'publisher': {
      'id': publisherId,
      'type': 'publisher',
      'name': publisher,
      'aliases': null,
      'languages': ['es-la'],
      'country_of_origin': 'MX',
      'founded': null,
      'closed': null,
    },
    'edition': {
      ...editionJson(),
      'language': {'iso': 'en', 'language': 'English (English)'},
      'override_text': null,
    },
    'type': 'volume',
    'format': 'paged',
    'medium': 'paperback',
    'status': 'releasing',
    'reading': 'rtl',
    'licensed': true,
    'count_main': 16,
    'count_extra': 0,
    'count_other': 0,
  };

  /// [media] adds the cover and a store link; widget tests leave it off, because image
  /// loading needs plugins the test host lacks.
  static Map<String, dynamic> fullJson({
    String contentRating = 'safe',
    bool media = true,
  }) => {
    'id': fullId,
    'series_id': 1002,
    'source_ids': [
      {'id': '9781646090709', 'name': 'square_enix'},
    ],
    'sub_title': 'The Rumour in the Rear Palace',
    'count_type': 'main',
    'images': [
      if (media)
        {
          'id': 57306,
          'series_id': 1002,
          'work_id': fullId,
          'type': 'volume',
          'content_rating': 'safe',
          'image': {
            'x150': {'x1': 'https://cdn.example/x150.jpg'},
            'x250': {'x1': 'https://cdn.example/x250.jpg'},
            'raw': {'url': 'https://images.example/raw.jpg'},
          },
        },
    ],
    'release_date': '2024-02-07',
    'sequence_string': '1',
    'sequence_numeric': 1,
    'identifiers': [
      {'id': '978-6-075-78567-7', 'name': 'isbn-13'},
    ],
    'trim': {'w_mm': 127, 'h_mm': 180.98},
    'description': {
      'desc': 'Maomao works as a servant in the imperial court.',
      'source': 'Panini Manga México',
      'license': null,
    },
    'note': 'Multiple covers',
    'pages': 176,
    'price': [
      {'value': 12.99, 'iso_code': 'usd'},
      {'value': 1200, 'iso_code': 'jpy'},
    ],
    'links': [
      if (media)
        {
          'type': 'publisher',
          'link': 'https://tiendapanini.com.mx/los-diarios-de-la-boticaria-n1',
          'language': 'es-la',
        },
    ],
    'inc_chapters': '1,2,3,4',
    'part_of_volume': null,
    'revision': null,
    'updated_at': '2026-05-16T14:33:04.350Z',
    'collections': [
      collectionJson(),
      collectionJson(
        id: '019e2e03-0000-765f-a2a3-0a93cd9debab',
        publisherId: 77,
        publisher: 'SQUARE ENIX Manga',
        title: 'The Apothecary Diaries',
      ),
    ],
    'series': {
      'id': 1002,
      'title': 'The Apothecary Diaries',
      'content_rating': contentRating,
    },
  };

  static Map<String, dynamic> sparseJson() => {
    'id': sparseId,
    'series_id': 1002,
    'source_ids': null,
    'sub_title': null,
    'count_type': 'main',
    'images': [],
    'release_date': null,
    'sequence_string': '2',
    'sequence_numeric': 2,
    'identifiers': null,
    'trim': null,
    'description': {'desc': null, 'source': null, 'license': null},
    'note': null,
    'pages': null,
    'price': [],
    'links': null,
    'inc_chapters': null,
    'part_of_volume': null,
    'revision': null,
    'updated_at': '2026-05-16T14:33:04.350Z',
    'collections': [],
    'series': {
      'id': 1002,
      'title': 'The Apothecary Diaries',
      'content_rating': 'safe',
    },
  };

  /// Routes for [FakeBackend]; null when [path] is not a work or edition.
  static (int, Object?)? respond(String path) {
    final work = RegExp(r'/v1/works/([^/]+)/full$').firstMatch(path);
    if (work != null) {
      return switch (work.group(1)) {
        fullId => (200, {'status': 200, 'data': fullJson(media: false)}),
        sparseId => (200, {'status': 200, 'data': sparseJson()}),
        _ => (404, {'status': 404, 'message': 'Not Found'}),
      };
    }
    final edition = RegExp(r'/v1/editions/([^/]+)$').firstMatch(path);
    if (edition != null) {
      return switch (edition.group(1)) {
        editionId => (200, {'status': 200, 'data': editionJson()}),
        sparseEditionId => (200, {'status': 200, 'data': sparseEditionJson()}),
        'all' => null,
        _ => (404, {'status': 404, 'message': 'Not Found'}),
      };
    }
    return null;
  }
}
