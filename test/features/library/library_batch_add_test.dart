import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  List<dynamic> bodyOf(http.Request r) => jsonDecode(r.body) as List;

  http.Response accepted(http.Request r, {Set<int> onAccount = const {}}) =>
      http.Response(
        jsonEncode({
          'status': 200,
          'data': [
            for (final item in bodyOf(r))
              {
                'series_id': item['series_id'],
                'action': onAccount.contains(item['series_id'])
                    ? 'skipped'
                    : 'created',
              },
          ],
        }),
        200,
      );

  Future<http.Response> emptyFeed() async => http.Response(
    jsonEncode({
      'data': const [],
      'pagination': {'more': false},
    }),
    200,
  );

  List<http.Request> posts() =>
      h.requests.where((r) => r.method == 'POST').toList();

  test(
    'sends insert_only chunks of 100 and splits added from skipped',
    () async {
      final ids = [for (var i = 1; i <= 150; i++) '$i', 'not-a-number', '7'];

      final result = await h.withServer(
        (r) async =>
            r.method == 'GET' ? emptyFeed() : accepted(r, onAccount: {7, 120}),
        () => h.service.createLibraryEntriesBatch(ids, 'plan_to_read'),
      );

      expect(posts(), hasLength(2));
      for (final post in posts()) {
        expect(post.url.queryParameters['insert_only'], 'true');
      }
      expect(bodyOf(posts()[0]), hasLength(100));
      expect(bodyOf(posts()[1]), hasLength(50));
      expect(bodyOf(posts()[0]).first, {
        'series_id': 1,
        'state': 'plan_to_read',
      });
      expect(result.added, hasLength(148));
      expect(result.skipped, {'7', '120'});
      expect(result.failed, isEmpty);
      expect(h.requests.any((r) => r.method == 'GET'), isTrue);
    },
  );

  test('a later chunk failing keeps the accepted ones and syncs', () async {
    final ids = [for (var i = 1; i <= 250; i++) '$i'];

    final result = await h.withServer(
      (r) async => r.method == 'GET'
          ? emptyFeed()
          : posts().length == 2
          ? http.Response('busy', 500)
          : accepted(r),
      () => h.service.createLibraryEntriesBatch(ids, 'reading'),
    );

    expect(posts(), hasLength(2));
    expect(result.added, hasLength(100));
    expect(result.failed, hasLength(150));
    expect(h.requests.any((r) => r.method == 'GET'), isTrue);
  });

  test('a first chunk failing throws and does not sync', () async {
    await expectLater(
      h.withServer(
        (_) async => http.Response('nope', 422),
        () => h.service.createLibraryEntriesBatch(['1'], 'reading'),
      ),
      throwsA(isA<ApiException>()),
    );
    expect(h.requests.where((r) => r.method == 'GET'), isEmpty);
  });
}
