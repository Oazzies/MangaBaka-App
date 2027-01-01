import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/activity/controllers/series_history_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

import '../../support/activity_fixtures.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => true;

  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('tok');
}

void main() {
  const entryPath = '/v1/my/library/920';
  late List<Uri> requests;
  late FutureOr<(int, Object)> Function(Uri) entryAnswer;
  late (int, Object) Function(Uri) feedAnswer;
  late SeriesHistoryController controller;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    requests = [];
    entryAnswer = (_) => (200, ActivityFixtures.entry());
    feedAnswer = (uri) =>
        (200, ActivityFixtures.history(uri.queryParameters['cursor']));
    final client = MockClient((r) async {
      requests.add(r.url);
      final (status, body) = r.url.path == entryPath
          ? await entryAnswer(r.url)
          : feedAnswer(r.url);
      return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
    });
    controller = SeriesHistoryController(
      service: ActivityService(client: client, auth: _Auth()),
      seriesId: 920,
    );
  });

  tearDown(() {
    controller.dispose();
    return resetServiceLocator();
  });

  Iterable<Uri> feedCalls() => requests.where((u) => u.path != entryPath);

  test('asks for this series only, grouped as the profile is', () async {
    await controller.feed.refresh();
    await controller.feed.loadMore();
    expect(feedCalls().map((u) => u.queryParameters['cursor']), [null, 'c2']);
    for (final uri in feedCalls()) {
      expect(uri.path, '/v2/my/activity');
      expect(uri.queryParametersAll['series_id'], ['920']);
      expect(uri.queryParameters.containsKey('window'), isFalse);
      expect(uri.queryParameters.containsKey('not_content_rating'), isFalse);
    }
    expect(controller.feed.hasMore, isFalse);
    expect(controller.feed.cards, everyElement(isA<ActivitySeriesCard>()));
  });

  test('the dates are there when the first cards are', () async {
    String? startedWithCards;
    controller.feed.addListener(() {
      if (controller.feed.cards.isNotEmpty) {
        startedWithCards ??= controller.entry.startDate ?? 'none';
      }
    });
    await controller.feed.refresh();
    expect(startedWithCards, '2024-03-03');
    expect(controller.entry.finishDate, '2026-11-17');
  });

  test('older pages do not ask for the dates again', () async {
    await controller.feed.refresh();
    await controller.feed.loadMore();
    expect(requests.where((u) => u.path == entryPath), hasLength(1));
  });

  test('without dates the steps still load', () async {
    entryAnswer = (_) => (404, {'status': 404});
    await controller.feed.refresh();
    expect(controller.feed.error, isNull);
    expect(controller.feed.cards, isNotEmpty);
    expect(controller.entry.isEmpty, isTrue);
  });

  testWidgets('dates that hang hold the steps up only briefly', (tester) async {
    entryAnswer = (_) => Completer<(int, Object)>().future;
    unawaited(controller.feed.refresh());
    await tester.pump(const Duration(seconds: 1));
    expect(controller.feed.initialLoading, isTrue);
    await tester.pump(SeriesHistoryController.datesGrace);
    await tester.pump();
    expect(controller.feed.cards, isNotEmpty);
    expect(controller.entry.isEmpty, isTrue);
    // The request itself times out later.
    await tester.pump(const Duration(minutes: 2));
  });

  test('a refresh that cannot read the dates keeps the known ones', () async {
    await controller.feed.refresh();
    entryAnswer = (_) => (500, {'status': 500});
    await controller.feed.refresh();
    expect(controller.feed.error, isNull);
    expect(controller.entry.startDate, '2024-03-03');
  });

  test('steps that cannot be read surface their error', () async {
    feedAnswer = (_) => (500, {'status': 500});
    await controller.feed.refresh();
    expect(
      controller.feed.error,
      isA<ApiException>().having((e) => e.statusCode, 'status', 500),
    );
  });
}
