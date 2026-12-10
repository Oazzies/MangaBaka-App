/// Shapes copied from live public responses (2026-12-08) and the OpenAPI spec.
library;

Map<String, dynamic> seriesBannerJson({String rating = 'safe'}) => {
  'source': 'series',
  'image_id': 138501,
  'series_id': 222,
  'url':
      'https://images.mangabaka.dev/b/c/3/3/8/8/2/8/f7ca/44c8/942b/0fe2b9fafa3d',
  'content_rating': rating,
  'width': 1737,
  'height': 2475,
  'cropped_url':
      'https://wsrv.nl/?url=https%3A%2F%2Fimages.mangabaka.dev%2Fb%2Fc%2F3%2F3'
      '%2F8%2F8%2F2%2F8%2Ff7ca%2F44c8%2F942b%2F0fe2b9fafa3d&cx=0%25&cy=56.99%25'
      '&cw=100%25&ch=21.93%25&precrop=&we=',
  'series': {
    'id': 222,
    'canonical_url': 'https://mangabaka.org/manga/222/The-Apothecary-Diaries',
    'titles': [
      {
        'language': 'ko',
        'traits': ['official'],
        'title': '약사의 혼잣말',
        'is_primary': true,
      },
      {
        'language': 'en',
        'traits': ['official'],
        'title': 'The Apothecary Diaries',
        'is_primary': true,
      },
      {
        'language': 'ja-Latn',
        'traits': ['native'],
        'title': 'Kusuriya no Hitorigoto',
        'is_primary': true,
      },
      {
        'language': 'ja',
        'traits': ['native'],
        'title': '薬屋のひとりごと',
        'is_primary': true,
      },
    ],
    'type': 'manga',
    'content_rating': rating,
  },
};

Map<String, dynamic> uploadBannerJson() => {
  'source': 'upload',
  'url': 'https://uploads.mangabaka.org/banners/abc.webp',
  'width': 2000,
  'height': 500,
  'cropped_url':
      'https://wsrv.nl/?url=https%3A%2F%2Fuploads.mangabaka.org'
      '%2Fbanners%2Fabc.webp&cx=0%25&cy=0%25&cw=100%25&ch=100%25&precrop=&we=',
  'series': null,
};

Map<String, dynamic> profileJson({
  Object? banner,
  String? bio,
  List<String> links = const ['https://expressional.social/@jippi'],
}) => {
  'bio':
      bio ??
      'Hello! I’m the founder and lead dev of MangaBaka and I like Maomao \n\n'
          'MB!222 \n\nI wish PUBLISHER!180 shipped my slop faster',
  'links': links,
  'banner': banner,
  'banner_frame': {'x': 50, 'y': 73, 'zoom': 80},
};

Map<String, dynamic> myProfileResponse({
  Object? banner,
  List<String> links = const ['https://expressional.social/@jippi'],
}) => {'status': 200, 'data': profileJson(banner: banner, links: links)};

Map<String, dynamic> publicProfileResponse({
  Object? banner,
  List<String> links = const ['https://expressional.social/@jippi'],
}) => {
  'status': 200,
  'data': {
    'user': <String, dynamic>{
      'username': 'Jippi',
      'display_name': 'Jippi',
      'avatar_url':
          'https://uploads.mangabaka.org/avatar/074219aaf1f265df4487d5b6edb84ccf.webp',
    },
    'profile': profileJson(banner: banner, links: links),
    'layout_mode': 'custom',
    'blocks': [
      {
        'id': '9aa8d00d-631d-478b-b340-b693a6879483',
        'key': 'split',
        'version': 1,
        'config': {'columns': []},
        'state': 'ready',
        'state_description': null,
        'data': {'columns': []},
      },
      {
        'id': 'f8e1c15d-a779-4f2c-bbad-9660a3cb0dd4',
        'key': 'activity_heatmap',
        'version': 1,
        'config': {},
        'state': 'ready',
        'state_description': null,
        'data': {'days': []},
      },
    ],
  },
};

const recurringTierId = '01a10d40-1c6e-7e61-b58b-9fb6c3a98ff1';
const oneOffTierId = '01a10d40-1c70-7050-bd68-a1c5bd07e709';

Map<String, dynamic> _tier(String id, String label, String description) => {
  'id': id,
  'threshold': 0,
  'label': label,
  'description': description,
  'image': {
    'light': 'https://mangabaka.org/badges/$id/active/light.svg',
    'dark': 'https://mangabaka.org/badges/$id/active/dark.svg',
  },
  'lapsed_image': {
    'light': 'https://mangabaka.org/badges/$id/lapsed/light.svg',
    'dark': 'https://mangabaka.org/badges/$id/lapsed/dark.svg',
  },
};

Map<String, dynamic> badgeCatalogResponse() => {
  'status': 200,
  'data': [
    {
      'badge': 'supporter_recurring',
      'label': 'Monthly supporter',
      'description': 'Supports MangaBaka with a recurring donation',
      'tiers': [
        _tier(recurringTierId, 'Supporter', 'Supports MangaBaka every month'),
      ],
    },
    {
      'badge': 'supporter_one_off',
      'label': 'Supporter',
      'description': 'Donated to MangaBaka',
      'tiers': [_tier(oneOffTierId, 'Supporter', 'Donated to MangaBaka')],
    },
  ],
};

List<Map<String, dynamic>> earnedBadgesJson() => [
  {
    'badge': 'supporter_recurring',
    'tier_id': recurringTierId,
    'state': 'lapsed',
    'since': '2026-03-01T00:00:00Z',
  },
  {
    'badge': 'supporter_one_off',
    'tier_id': oneOffTierId,
    'state': 'active',
    'since': null,
  },
  {
    'badge': 'retired_badge',
    'tier_id': '00000000-0000-0000-0000-000000000000',
    'state': 'active',
    'since': null,
  },
];
