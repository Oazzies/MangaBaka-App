import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

Series newsSeries(String id) => Series.fromJson({'id': id, 'title': 'S$id'});

News newsItem(
  String id, {
  NewsKind kind = NewsKind.news,
  String day = '2026-01-01',
  List<String> series = const [],
}) => News(
  id: id,
  title: 'News $id',
  url: 'https://example.test/$id',
  author: '',
  source: 'ann',
  publishedAt: day,
  kind: kind,
  series: [for (final s in series) newsSeries(s)],
);

List<News> newsPage(int page, int size, {NewsKind? kind}) => [
  for (var i = 0; i < size; i++)
    newsItem('${kind?.name ?? ''}$page-$i', kind: kind ?? NewsKind.news),
];

typedef NewsRequest = ({NewsKind? kind, int page, int limit});

class FakeNewsService extends Fake implements NewsService {
  List<News> cached = const [];
  final asked = <NewsRequest>[];
  final held = <(NewsKind?, int), Completer<List<News>>>{};
  final answers = <(NewsKind?, int), List<News>>{};
  bool fail = false;

  List<int> get pages => [for (final r in asked) r.page];

  @override
  Future<List<News>> getCachedNews() async => cached;

  @override
  Future<List<News>> fetchNews({int page = 1, int limit = 10, NewsKind? kind}) {
    asked.add((kind: kind, page: page, limit: limit));
    final hold = held[(kind, page)];
    if (hold != null) return hold.future;
    if (fail) return Future.error(Exception('offline'));
    return Future.value(
      answers[(kind, page)] ?? newsPage(page, limit, kind: kind),
    );
  }
}

class FakeNewsLibrary extends Fake implements LibraryService {
  final _entries = StreamController<List<LibraryEntry>>.broadcast(sync: true);

  void hold(List<String> ids) => _entries.add([
    for (final id in ids)
      LibraryEntry(id: 'e$id', state: 'reading', series: newsSeries(id)),
  ]);

  @override
  Stream<List<LibraryEntry>> watchEntriesFromDb() => _entries.stream;
}
