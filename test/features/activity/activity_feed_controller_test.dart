import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';

import '../../support/activity_fixtures.dart';

class _Call {
  final ActivityQuery query;
  final String? cursor;
  final int limit;
  final Completer<ActivityPage> result = Completer();

  _Call(this.query, this.cursor, this.limit);
}

void main() {
  late List<_Call> calls;
  late ActivityFeedController controller;
  const query = ActivityQuery(
    window: ActivityWindow.oneDay,
    notContentRatings: ['pornographic'],
  );

  ActivityPage page(String? cursor) =>
      ActivityPage.fromJson(ActivityFixtures.page(cursor));

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    calls = [];
    controller = ActivityFeedController(
      query: query,
      pageSize: 12,
      load: (q, cursor, limit) {
        final call = _Call(q, cursor, limit);
        calls.add(call);
        return call.result.future;
      },
    );
  });

  tearDown(() {
    controller.dispose();
    return resetServiceLocator();
  });

  test('the first load fills the cards', () async {
    final done = controller.refresh();
    expect(controller.initialLoading, isTrue);
    calls.single.result.complete(page(null));
    await done;
    expect(controller.initialLoading, isFalse);
    expect(controller.cards, hasLength(13));
    expect(controller.hasMore, isTrue);
    expect(calls.single.cursor, isNull);
    expect(calls.single.limit, 12);
  });

  test('loading more sends the cursor with the same query', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    expect(controller.loading, isTrue);
    expect(controller.refreshing, isFalse);
    expect(controller.cards, hasLength(13));
    calls[1].result.complete(page('c2'));
    await more;
    expect(calls[1].cursor, 'c2');
    expect(identical(calls[1].query, calls[0].query), isTrue);
    expect(identical(calls[1].query, query), isTrue);
    expect(controller.cards, hasLength(25));
    expect(controller.hasMore, isFalse);
    await controller.loadMore();
    expect(calls, hasLength(2));
  });

  test('a second loadMore while one is in flight sends nothing', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    unawaited(controller.loadMore());
    unawaited(controller.loadMore());
    expect(calls, hasLength(2));
  });

  test('refresh keeps the visible cards until the new page lands', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final again = controller.refresh();
    expect(controller.cards, hasLength(13));
    expect(controller.initialLoading, isFalse);
    expect(controller.refreshing, isTrue);
    calls[1].result.complete(
      ActivityPage(
        cards: [ActivityCard.tryParse(ActivityFixtures.bulkCard())!],
        cursor: null,
        hasMore: false,
      ),
    );
    await again;
    expect(controller.cards, hasLength(1));
  });

  test('a page from a superseded load is dropped', () async {
    final first = controller.refresh();
    final second = controller.refresh();
    calls[1].result.complete(page('c2'));
    calls[0].result.complete(page(null));
    await Future.wait([first, second]);
    expect(controller.cards.first.id, '3h:s:7040');
  });

  test('a refused cursor starts over from the first page', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.completeError(
      ApiException(message: 'bad cursor', statusCode: 400),
    );
    await pumpEventQueue();
    expect(calls, hasLength(3));
    expect(calls[2].cursor, isNull);
    expect(controller.cards, hasLength(13));
    calls[2].result.complete(page(null));
    await more;
    expect(controller.error, isNull);
    expect(controller.cards, hasLength(13));
  });

  test('a cursor refused again after the restart surfaces the error', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.completeError(
      ApiException(message: 'bad cursor', statusCode: 400),
    );
    await pumpEventQueue();
    calls[2].result.complete(page(null));
    await more;
    final again = controller.loadMore();
    calls[3].result.completeError(
      ApiException(message: 'bad cursor', statusCode: 400),
    );
    await again;
    expect(calls, hasLength(4));
    expect(controller.error, isA<ApiException>());
    expect(controller.loading, isFalse);
    expect(controller.cards, hasLength(13));
  });

  test('a page fetched by cursor earns another restart', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.completeError(
      ApiException(message: 'bad cursor', statusCode: 400),
    );
    await pumpEventQueue();
    calls[2].result.complete(page(null));
    await more;
    final next = controller.loadMore();
    calls[3].result.complete(
      ActivityPage(cards: const [], cursor: 'c3', hasMore: true),
    );
    await next;
    final last = controller.loadMore();
    calls[4].result.completeError(
      ApiException(message: 'bad cursor', statusCode: 400),
    );
    await pumpEventQueue();
    expect(calls, hasLength(6));
    expect(calls[5].cursor, isNull);
    calls[5].result.complete(page(null));
    await last;
    expect(controller.error, isNull);
  });

  test('another failure keeps the cards and reports the error', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.completeError(NetworkException(message: 'offline'));
    await more;
    expect(controller.error, isA<NetworkException>());
    expect(controller.cards, hasLength(13));
    expect(controller.loading, isFalse);
    expect(controller.hasMore, isTrue);
  });

  test('retry repeats a failed refresh, not a page of older cards', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final again = controller.refresh();
    calls[1].result.completeError(NetworkException(message: 'offline'));
    await again;
    expect(controller.error, isA<NetworkException>());
    unawaited(controller.retry());
    expect(calls, hasLength(3));
    expect(calls[2].cursor, isNull);
    expect(controller.refreshing, isTrue);
  });

  test('retry repeats a failed page with its cursor', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.completeError(NetworkException(message: 'offline'));
    await more;
    unawaited(controller.retry());
    expect(calls, hasLength(3));
    expect(calls[2].cursor, 'c2');
  });

  test('a card already shown is not added twice', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final more = controller.loadMore();
    calls[1].result.complete(page(null));
    await more;
    expect(controller.cards, hasLength(13));
  });

  test('clear forgets the cards and drops a load in flight', () async {
    final first = controller.refresh();
    calls[0].result.complete(page(null));
    await first;
    final again = controller.refresh();
    controller.clear();
    expect(controller.cards, isEmpty);
    expect(controller.loading, isFalse);
    calls[1].result.complete(page(null));
    await again;
    expect(controller.cards, isEmpty);
    await controller.loadMore();
    expect(calls, hasLength(2));
  });

  test('a refresh after dispose sends nothing', () async {
    controller.dispose();
    await controller.refresh();
    expect(calls, isEmpty);
    controller = ActivityFeedController(
      query: query,
      load: (_, _, _) async => page(null),
    );
  });

  test('nothing is notified after dispose', () async {
    final first = controller.refresh();
    controller.dispose();
    calls[0].result.complete(page(null));
    await first;
    controller = ActivityFeedController(
      query: query,
      load: (_, _, _) async => page(null),
    );
  });
}
