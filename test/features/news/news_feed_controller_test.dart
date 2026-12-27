import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';

News _news(String id) => News(
  id: id,
  title: 'News $id',
  url: 'https://example.test/$id',
  author: '',
  source: 'ann',
  publishedAt: '2026-01-01',
  series: const [],
);

List<News> _page(int page, int size) => [
  for (var i = 0; i < size; i++) _news('$page-$i'),
];

class _Service extends Fake implements NewsService {
  List<News> cached = const [];
  final requested = <int>[];
  final held = <int, Completer<List<News>>>{};
  bool fail = false;

  @override
  Future<List<News>> getCachedNews() async => cached;

  @override
  Future<List<News>> fetchNews({int page = 1, int limit = 10, NewsKind? kind}) {
    requested.add(page);
    final hold = held[page];
    if (hold != null) return hold.future;
    if (fail) return Future.error(Exception('offline'));
    return Future.value(_page(page, limit));
  }
}

void main() {
  late _Service service;
  late NewsFeedController feed;

  setUp(() {
    service = _Service();
    feed = NewsFeedController(service: service, pageSize: 3);
  });

  tearDown(() => feed.dispose());

  test('start shows the cache, then replaces it with page one', () async {
    service.cached = [_news('old')];
    final seen = <List<String>>[];
    feed.addListener(() => seen.add(feed.items.map((n) => n.id).toList()));

    await feed.start();

    expect(seen.first, ['old']);
    expect(feed.items.map((n) => n.id), ['1-0', '1-1', '1-2']);
  });

  test('a refresh during load more is not dropped and wins', () async {
    await feed.refresh();
    service.held[2] = Completer();
    final more = feed.loadMore();

    await feed.refresh();
    service.held[2]!.complete(_page(2, 3));
    await more;

    expect(feed.items.map((n) => n.id), ['1-0', '1-1', '1-2']);
    expect(feed.loadingMore, isFalse);
  });

  test('a failed page waits for a retry instead of refetching', () async {
    await feed.refresh();
    service.fail = true;

    await feed.loadMore();
    await feed.loadMore();

    expect(service.requested, [1, 2]);
    expect(feed.loadMoreFailed, isTrue);
    expect(feed.errorKey, isNull);

    service.fail = false;
    await feed.retryLoadMore();
    expect(feed.items, hasLength(6));
  });

  test(
    'a failed first load reports an error key; a later one keeps items',
    () async {
      service.fail = true;
      await feed.refresh();
      expect(feed.errorKey, isNotNull);

      service.fail = false;
      await feed.refresh();
      service.fail = true;
      await feed.refresh();
      expect(feed.errorKey, isNull);
      expect(feed.items, hasLength(3));
    },
  );
}
