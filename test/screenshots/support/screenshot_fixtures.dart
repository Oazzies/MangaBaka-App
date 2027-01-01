import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/fake_backend.dart';

const phoneLogicalSize = Size(430, 932);
const phoneDpr = 2.5;
const _coverAsset = 'assets/series_222_cover.jpg';

const _symbolFamily = 'ScreenshotSymbols';
const _symbolFonts = [
  'C:/Windows/Fonts/seguisym.ttf',
  '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  '/System/Library/Fonts/Apple Symbols.ttf',
];

const _titles = [
  'Solo Leveling',
  'Frieren: Beyond Journey\'s End',
  'The Apothecary Diaries',
  'Nano Machine',
  'The Novel\'s Extra',
  'Alya Sometimes Hides Her Feelings',
  'Vagabond',
  'One Punch-Man',
  'Kaguya-sama: Love Is War',
  'Oyasumi Punpun',
  'Chainsaw Man',
  'Dandadan',
];

Future<void> loadSymbolFont() async {
  final file = _symbolFonts.map(File.new).where((f) => f.existsSync());
  if (file.isEmpty) return;
  final bytes = ByteData.sublistView(file.first.readAsBytesSync());
  await (FontLoader(_symbolFamily)..addFont(Future.value(bytes))).load();
}

ThemeData screenshotTheme() {
  final theme = AppTheme.build(inkPalette, showTooltips: false);
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamilyFallback: [_symbolFamily]),
  );
}

class ScreenshotBackend extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) {
    final path = uri.path;
    if (path.endsWith('/series/3397')) {
      return (200, {'data': _featuredSeriesPayload()});
    }
    final isSearch = path.endsWith('/series/search');
    if (isSearch || path.endsWith('/recommendations')) {
      final series = [
        for (final (i, title) in _titles.indexed) _seriesPayload(i, title),
      ];
      return (
        200,
        {isSearch ? 'data' : 'results': series, 'total': series.length},
      );
    }
    if (path.endsWith('/v2/series/batch')) {
      final ids = uri.queryParametersAll['id'] ?? const [];
      return (
        200,
        {
          'data': [
            for (final i in ids.map((id) => int.parse(id) - 2000))
              if (i >= 0 && i < _titles.length) _seriesPayload(i, _titles[i]),
          ],
        },
      );
    }
    if (path.endsWith('/works/upcoming')) {
      return (
        200,
        {
          'data': [for (var i = 0; i < 6; i++) _upcomingWork(i)],
          'total': 6,
        },
      );
    }
    if (path.endsWith('/news')) {
      final page = int.tryParse(uri.queryParameters['page'] ?? '1') ?? 1;
      if (page != 1) return (200, {'data': [], 'total': 0});
      return (
        200,
        {
          'data': [
            {
              'id': 'news-1',
              'title':
                  'Dead Rock Manga Goes on Short Hiatus, Returns Next Month',
              'url': 'https://example.com/news/1',
              'author': 'Sam Rivers',
              'source_name': 'MangaBaka News',
              'published_at': '2026-10-18T12:00:00Z',
              'series': [_seriesPayload(0, 'DEAD ROCK')],
            },
            {
              'id': 'news-2',
              'title':
                  'Frieren: Beyond Journey\'s End Resumes Serialization This Fall',
              'url': 'https://example.com/news/2',
              'author': 'Robin Hale',
              'source_name': 'MangaBaka News',
              'published_at': '2026-10-15T09:30:00Z',
              'series': [_seriesPayload(1, 'Frieren: Beyond Journey\'s End')],
            },
            {
              'id': 'news-3',
              'title': 'Solo Leveling: Ragnarok Reveals New Key Visual',
              'url': 'https://example.com/news/3',
              'author': '',
              'source_name': 'MangaBaka News',
              'published_at': '2026-10-12T16:00:00Z',
              'series': [_seriesPayload(2, 'Solo Leveling')],
            },
          ],
          'total': 3,
        },
      );
    }
    return super.respond(uri);
  }
}

Map<String, dynamic> _upcomingWork(int i) => {
  'id': 'w$i',
  'series_id': 2000 + i,
  'sub_title': 'Volume ${i + 8}',
  'count_type': 'volume',
  'release_date': '2026-10-${20 + i ~/ 2}',
  'sequence_string': '${i + 8}',
  'collections': [
    {
      'title': _titles[i],
      'medium': 'paperback',
      'publisher': {'name': 'Yen Press'},
    },
  ],
};

Map<String, dynamic> _seriesPayload(int index, String title) => {
  'id': '${2000 + index}',
  'state': 'active',
  'title': title,
  'titles': [
    {'title': title, 'language': 'en', 'is_primary': true},
  ],
  'native_title': '',
  'type': const {0, 3, 4}.contains(index) ? 'manhwa' : 'manga',
  'status': index % 3 == 0 ? 'releasing' : 'completed',
  'is_licensed': true,
  'has_anime': index % 2 == 0,
  'content_rating': 'safe',
  'year': 2018 + (index % 7),
  'rating': '86.3',
  'cover': {'x350': _coverAsset, 'raw': _coverAsset},
  'genres': ['Action', 'Adventure', 'Fantasy', 'Drama', 'Shounen'],
  'genres_v2': [
    {'name': 'Action'},
    {'name': 'Adventure'},
    {'name': 'Fantasy'},
    {'name': 'Drama'},
    {'name': 'Shounen'},
  ],
  'tags': ['Dungeon', 'Magic', 'Overpowered Protagonist'],
  'authors': ['Chugong'],
  'artists': ['DUBU (REDICE STUDIO)'],
  'description':
      'In a world where awakened beings called "Hunters" must battle deadly '
      'monsters to protect humanity, Sung Jinwoo, nicknamed "the weakest '
      'hunter of all mankind," finds himself in a constant struggle for '
      'survival. One day, after a brutal encounter in an overpowered dungeon '
      'wipes out his party and threatens to end his life, a mysterious System '
      'chooses him as its sole player.',
  'total_chapters': '201',
  'final_volume': '15',
  'publishers': [
    {'name': 'D&C Media'},
  ],
  'links': [],
};

List<LibraryEntry> sampleLibrary() {
  return [
    for (var i = 0; i < _titles.length; i++)
      LibraryEntry(
        id: 'lib-$i',
        state: 'reading',
        progressChapter: 12 + i * 7,
        progressVolume: 2 + (i % 5),
        rating: 85 + (i % 14),
        updatedAt: DateTime.utc(2026, 10, 20, 12),
        createdAt: DateTime.utc(2025, 4, 1, 12),
        series: Series.fromJson(_seriesPayload(i, _titles[i])),
      ),
  ];
}

Map<String, dynamic> _featuredSeriesPayload() => {
  'id': '3397',
  'state': 'active',
  'title': 'The Apothecary Diaries',
  'titles': [
    {'title': 'The Apothecary Diaries', 'language': 'en', 'is_primary': true},
    {
      'title': 'Kusuriya no Hitorigoto',
      'language': 'ja-Latn',
      'is_primary': false,
    },
  ],
  'native_title': '',
  'type': 'manga',
  'status': 'releasing',
  'is_licensed': true,
  'has_anime': true,
  'content_rating': 'safe',
  'year': 2017,
  'rating': '89.4',
  'cover': {'x350': _coverAsset, 'raw': _coverAsset},
  'genres': ['Drama', 'Historical', 'Mystery', 'Slice of Life'],
  'genres_v2': [
    {'name': 'Drama'},
    {'name': 'Historical'},
    {'name': 'Mystery'},
    {'name': 'Slice of Life'},
  ],
  'tags': ['Medicine', 'Palace Intrigue', 'Smart Protagonist'],
  'authors': ['Natsu Hyuuga'],
  'artists': ['Nekokurage'],
  'description':
      'Maomao, an apothecary\'s daughter, has been plucked from her peaceful '
      'life and sold to the lowest echelons of the imperial court. Now merely '
      'a maid, Maomao settles into her new mundane life and hides her '
      'extensive knowledge of medicine in order to avoid any unwanted '
      'attention. When the emperor\'s infant children fall mysteriously ill, '
      'she cannot resist stepping in to solve the mystery.',
  'total_chapters': '80',
  'final_volume': '14',
  'publishers': [
    {'name': 'Square Enix'},
  ],
  'links': [],
};

Series featuredSeries() => Series.fromJson(_featuredSeriesPayload());

void usePhoneView(WidgetTester tester) {
  tester.view.devicePixelRatio = phoneDpr;
  tester.view.physicalSize = phoneLogicalSize * phoneDpr;
  tester.view.padding = const FakeViewPadding(
    top: 30 * phoneDpr,
    bottom: 24 * phoneDpr,
  );
  addTearDown(tester.view.reset);
}

Future<void> captureBoundary(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
  bool writeFiles,
  String outputDir,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  if (!writeFiles) return;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: phoneDpr);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = Directory(outputDir)..createSync(recursive: true);
    File('${dir.path}/$filename').writeAsBytesSync(
      byteData!.buffer.asUint8List(),
    );
  });
}
