import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';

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

  test('keeps the articles about a series in the library', () async {
    library.hold(['7']);
    service.answers[(null, 1)] = [
      newsItem('a', series: ['7']),
      newsItem('b', series: ['8']),
    ];
    await feed.refresh();
    feed.setOnlyLibrary(true);
    expect(ids(), ['a']);

    library.hold(['7', '8']);
    expect(ids(), ['a', 'b']);
  });

  test('the earlier articles stay up until one is about the library', () async {
    library.hold(['7']);
    await feed.refresh();
    final next = service.held[(null, 2)] = Completer();
    feed.setOnlyLibrary(true);
    final looking = feed.fill();
    expect(ids(), ['1-0', '1-1', '1-2']);
    expect(feed.switching, isTrue);

    next.complete([
      newsItem('mine', series: ['7']),
    ]);
    await looking;
    expect(ids(), ['mine']);
    expect(feed.switching, isFalse);
  });

  test('a refresh keeps them up while it looks further back again', () async {
    library.hold(['7']);
    final mine = [
      newsItem('mine', series: ['7']),
    ];
    service.answers[(null, 2)] = mine;
    await feed.refresh();
    feed.setOnlyLibrary(true);
    await feed.fill();
    expect(ids(), ['mine']);

    final next = service.held[(null, 2)] = Completer();
    await feed.refresh();
    expect(feed.pending, isTrue);
    expect(ids(), ['mine']);

    final looking = feed.fill();
    next.complete(mine);
    await looking;
    expect(ids(), ['mine']);
    expect(feed.pending, isFalse);
  });

  test('looks through a few pages, then waits to be asked', () async {
    library.hold(['7']);
    await feed.refresh();
    service.asked.clear();
    feed.setOnlyLibrary(true);
    expect(feed.pending, isTrue, reason: 'it has yet to look');

    await feed.fill();
    expect(service.pages, [2, 3, 4, 5, 6]);
    expect(feed.pending, isFalse);
    expect(feed.items, isEmpty);
    expect(feed.canLookFurther, isTrue);

    await feed.fill();
    expect(service.pages, hasLength(5));

    await feed.loadMore();
    expect(service.pages, hasLength(10));
  });

  test('stops looking once it has enough to show', () async {
    library.hold(['7']);
    await feed.refresh();
    service.asked.clear();
    service.answers[(null, 2)] = [
      for (var i = 0; i < NewsFeedController.enough; i++)
        newsItem('m$i', series: ['7']),
    ];
    feed.setOnlyLibrary(true);
    await feed.fill();

    expect(service.pages, [2]);
    expect(feed.items, hasLength(NewsFeedController.enough));
  });

  test('a big library goes on without being asked', () async {
    library.hold(['7']);
    await feed.refresh();
    service.asked.clear();
    for (var page = 2; page <= 9; page++) {
      service.answers[(null, page)] = [
        for (var i = 0; i < NewsFeedController.enough; i++)
          newsItem('$page-$i', series: ['7']),
      ];
    }
    feed.setOnlyLibrary(true);
    for (var i = 0; i < 7; i++) {
      await feed.fill();
    }
    expect(service.pages, [2, 3, 4, 5, 6, 7, 8]);
  });

  test('an empty library is never looked for', () async {
    library.hold([]);
    await feed.refresh();
    service.asked.clear();
    feed.setOnlyLibrary(true);
    await feed.fill();

    expect(service.asked, isEmpty);
    expect(feed.waiting, isFalse);
    expect(feed.canLookFurther, isFalse);
    expect(feed.libraryIsEmpty, isTrue);
  });

  test('switching it on starts over with the page still loading', () async {
    library.hold(['7']);
    await feed.refresh();
    final slow = service.held[(null, 2)] = Completer();
    final more = feed.loadMore();
    feed.setOnlyLibrary(true);
    expect(feed.loadingMore, isFalse);

    service.held.clear();
    await feed.fill();
    expect(service.pages, [1, 2, 2, 3, 4, 5, 6]);

    slow.complete([
      newsItem('late', series: ['7']),
    ]);
    await more;
    expect(feed.items, isEmpty);
  });

  test('a search that fails with nothing to show says why', () async {
    library.hold(['7']);
    await feed.refresh();
    service.fail = true;
    feed.setOnlyLibrary(true);
    await feed.fill();
    expect(feed.errorKey, isNotNull);
    expect(feed.loadMoreFailed, isFalse);
    expect(feed.waiting, isFalse);
    expect(feed.canLookFurther, isFalse);

    service.fail = false;
    service.answers[(null, 2)] = [
      newsItem('mine', series: ['7']),
    ];
    await feed.refresh();
    await feed.fill();
    expect(feed.errorKey, isNull);
    expect(ids(), ['mine']);
  });

  test('all news goes on after a failed search for the library', () async {
    library.hold(['7']);
    await feed.refresh();
    service.fail = true;
    feed.setOnlyLibrary(true);
    await feed.fill();

    service.fail = false;
    feed.setOnlyLibrary(false);
    expect(feed.errorKey, isNull);
    await feed.fill();
    expect(ids(), hasLength(6));
  });

  test('picking the library looks again after a failed page', () async {
    library.hold(['7']);
    await feed.refresh();
    service.fail = true;
    await feed.fill();
    expect(feed.loadMoreFailed, isTrue);

    feed.setOnlyLibrary(true);
    expect(feed.pending, isTrue);
  });
}
