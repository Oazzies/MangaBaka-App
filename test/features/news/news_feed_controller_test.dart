import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

import '../../support/news_feed_fakes.dart';

void main() {
  late FakeNewsService service;
  late FakeNewsLibrary library;
  late NewsFeedController feed;

  List<String> ids() => [for (final n in feed.items) n.id];

  setUp(() {
    service = FakeNewsService();
    library = FakeNewsLibrary();
    feed = NewsFeedController(service: service, library: library, pageSize: 3);
  });

  tearDown(() => feed.dispose());

  test('start shows the cache, then replaces it with page one', () async {
    service.cached = [newsItem('old')];
    final seen = <List<String>>[];
    feed.addListener(() => seen.add(ids()));
    expect(feed.waiting, isTrue, reason: 'nothing has been asked yet');

    await feed.start();

    expect(seen.first, ['old']);
    expect(ids(), ['1-0', '1-1', '1-2']);
  });

  test('page one takes the place of the cache after a failed start', () async {
    service
      ..cached = [newsItem('old')]
      ..fail = true;
    await feed.start();
    expect(ids(), ['old']);

    service.fail = false;
    await feed.loadMore();
    expect(ids(), ['1-0', '1-1', '1-2']);
    await feed.loadMore();
    expect(service.pages, [1, 1, 2]);
  });

  test('a refresh during load more is not dropped and wins', () async {
    await feed.refresh();
    service.held[(null, 2)] = Completer();
    final more = feed.loadMore();

    await feed.refresh();
    service.held[(null, 2)]!.complete(newsPage(2, 3));
    await more;

    expect(ids(), ['1-0', '1-1', '1-2']);
    expect(feed.loadingMore, isFalse);
  });

  test('a failed page waits for a retry instead of refetching', () async {
    await feed.refresh();
    service.fail = true;

    await feed.loadMore();
    await feed.loadMore();

    expect(service.pages, [1, 2]);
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

  test('groups the articles by day', () async {
    service.answers[(null, 1)] = [
      newsItem('a', day: '2026-12-26T00:00:00.000Z'),
      newsItem('b', day: '2026-12-26T00:00:00.000Z'),
      newsItem('c', day: '2026-12-24T00:00:00.000Z'),
    ];
    await feed.refresh();

    expect(
      [for (final d in feed.days) (d.day, d.items.map((n) => n.id).join())],
      [(DateTime(2026, 12, 26), 'ab'), (DateTime(2026, 12, 24), 'c')],
    );
  });

  test('a day is one group in whatever order its articles come', () async {
    service.answers[(null, 1)] = [
      newsItem('a', day: '2026-12-26'),
      newsItem('b', day: '2026-12-24'),
      newsItem('c', day: '2026-12-26'),
    ];
    await feed.refresh();

    expect(
      [for (final d in feed.days) d.items.map((n) => n.id).join()],
      ['ac', 'b'],
    );
  });

  group('kinds', () {
    test('a kind starts with the articles already loaded', () async {
      service.answers[(null, 1)] = [
        newsItem('n1'),
        newsItem('r1', kind: NewsKind.review),
        newsItem('n2'),
      ];
      service.held[(NewsKind.review, 1)] = Completer();
      await feed.refresh();

      final switched = feed.setKind(NewsKind.review);
      expect(ids(), ['r1']);
      expect(feed.switching, isTrue);

      service.held[(NewsKind.review, 1)]!.complete([
        newsItem('r1', kind: NewsKind.review),
        newsItem('r2', kind: NewsKind.review),
      ]);
      await switched;
      expect(ids(), ['r1', 'r2']);
      expect(feed.hasMore, isFalse);
      expect(feed.switching, isFalse);
    });

    test('with none loaded yet, the earlier articles stay up', () async {
      await feed.refresh();
      service.held[(NewsKind.releases, 1)] = Completer();

      final switched = feed.setKind(NewsKind.releases);
      expect(ids(), ['1-0', '1-1', '1-2']);
      expect(feed.waiting, isFalse);

      service.held[(NewsKind.releases, 1)]!.complete([
        newsItem('list', kind: NewsKind.releases),
      ]);
      await switched;
      expect(ids(), ['list']);
    });

    test('a kind that fails to load says so', () async {
      await feed.refresh();
      service.fail = true;
      await feed.setKind(NewsKind.releases);

      expect(feed.items, isEmpty);
      expect(feed.errorKey, isNotNull);

      final retry = feed.refresh();
      expect(feed.items, isEmpty, reason: 'the other kind is long gone');
      expect(feed.waiting, isTrue);
      await retry;
    });

    test('going back to a loaded kind asks nothing', () async {
      await feed.refresh();
      await feed.loadMore();
      await feed.setKind(NewsKind.review);
      service.asked.clear();

      await feed.setKind(null);
      expect(service.asked, isEmpty);
      expect(feed.items, hasLength(6));

      await feed.loadMore();
      expect(service.pages, [3]);
    });

    test('a refresh renews the other kinds on their next visit', () async {
      await feed.refresh();
      await feed.setKind(NewsKind.review);
      await feed.refresh();
      service.asked.clear();

      await feed.setKind(null);
      expect(service.asked, [(kind: null, page: 1, limit: 3)]);
    });

    test('leaving a kind drops what was still loading for it', () async {
      await feed.refresh();
      service.held[(NewsKind.review, 1)] = Completer();
      final review = feed.setKind(NewsKind.review);
      await feed.setKind(null);
      service.held[(NewsKind.review, 1)]!.complete([newsItem('late')]);
      await review;

      expect(ids(), ['1-0', '1-1', '1-2']);
      expect(feed.refreshing, isFalse);
    });

    test('release lists, long as they are, come a few at a time', () async {
      feed.dispose();
      feed = NewsFeedController(service: service, library: library);
      await feed.setKind(NewsKind.releases);
      expect(service.asked.single.limit, NewsFeedController.releasesPageSize);
    });
  });
}
