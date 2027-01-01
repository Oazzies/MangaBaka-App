import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/statistics_fixtures.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  String? account = 'u1';

  @override
  MbProfile? get cachedProfile =>
      account == null ? null : MbProfile(id: account!, role: '', scopes: []);

  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('token');
}

void main() {
  late AppDatabase db;
  late _Auth auth;
  late FakeReadingHistory history;
  late List<Uri> requests;
  late http.Response Function(Uri uri) answer;

  http.Response privatePage(List<int> ids, {bool more = false}) =>
      http.Response(
        jsonEncode({
          'status': 200,
          'pagination': {'next': more ? 'https://example.org/next' : null},
          'data': [
            for (final id in ids)
              {
                'entry': {'series_id': id, 'is_private': true},
              },
          ],
        }),
        200,
      );

  YearInReviewService service({DateTime? now}) => YearInReviewService(
    history: history,
    database: db,
    auth: auth,
    client: MockClient((request) async {
      requests.add(request.url);
      return answer(request.url);
    }),
    clock: () => now ?? DateTime(2027, 1, 10),
  );

  Future<void> own(String id, String title, {int? rating, String? genres}) =>
      db.transaction(() async {
        final entry = StatisticsFixtures.entry(
          id,
          title,
          rating: rating,
          genres: genres ?? '[]',
        );
        await db.into(db.seriesTable).insert(entry.series);
        await db.into(db.libraryEntriesTable).insert(entry.libraryEntry);
      });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = _Auth();
    requests = [];
    answer = (_) => privatePage([]);
    history = FakeReadingHistory([
      StatisticsFixtures.card(3, DateTime(2027, 1, 2), chapters: 9),
      StatisticsFixtures.card(2, DateTime(2026, 8, 2), chapters: 5),
      StatisticsFixtures.card(1, DateTime(2026, 2, 2), chapters: 7),
    ]);
  });
  tearDown(() => db.close());

  test('only whole years since the log began can be opened', () {
    expect(service(now: DateTime(2026, 12, 31)).years, isEmpty);
    expect(service(now: DateTime(2027)).years, [2026]);
    expect(service(now: DateTime(2029, 6)).years, [2028, 2027, 2026]);
  });

  group('on the profile', () {
    test('last year shows through the end of February', () async {
      expect(await service(now: DateTime(2027)).featured(), 2026);
      expect(await service(now: DateTime(2027, 2, 28, 23)).featured(), 2026);
      expect(await service(now: DateTime(2027, 3)).featured(), isNull);
      expect(await service(now: DateTime(2026, 1, 5)).featured(), isNull);
    });

    test('not for a year without reading, or signed out', () async {
      history.cards = [
        StatisticsFixtures.card(3, DateTime(2027, 1, 2), chapters: 9),
        StatisticsFixtures.card(2, DateTime(2026, 8, 2), state: 'dropped'),
      ];
      expect(await service().featured(), isNull);
      auth.account = null;
      expect(await service().featured(), isNull);
    });

    test('the answer is asked once per account', () async {
      await service().featured();
      expect(await service().featured(), 2026);
      expect(history.asked, hasLength(1));

      history.cards = [];
      auth.account = 'u2';
      expect(await service().featured(), isNull);
      expect(history.asked, hasLength(2));
    });

    test('a failed check is not remembered', () async {
      history.failure = NetworkException(message: 'offline');
      await expectLater(service().featured(), throwsA(isA<NetworkException>()));
      history.failure = null;
      expect(await service().featured(), 2026);
    });
  });

  test('a review joins the log with the library', () async {
    await own('1', 'One', rating: 80, genres: '["drama"]');
    await own('3', 'Next year', rating: 100);
    final review = await service().load(2026);
    expect(history.asked, [DateTime(2026)]);
    expect(review.owner, 'u1');
    expect(review.chapters, 12);
    expect([for (final s in review.highlights.rated) s.series.title], ['One']);
    expect(review.highlights.genres.single.name, 'drama');
  });

  group('for others', () {
    setUp(() async {
      await own('1', 'One', rating: 80);
      await own('2', 'Two', rating: 90);
    });

    Future<List<String>> shared() async {
      final reviews = service();
      final highlights = await reviews.shareable(await reviews.load(2026));
      return [for (final s in highlights.rated) s.series.title];
    }

    test('every page of private entries is left out', () async {
      answer = (uri) => uri.queryParameters['page'] == '1'
          ? privatePage([44], more: true)
          : privatePage([2]);
      expect(await shared(), ['One']);
      expect(requests, hasLength(2));
      expect(requests.first.path, endsWith('/v2/my/library'));
      expect(requests.first.queryParameters['is_private'], 'true');
    });

    test('nothing is shared when that is unknown', () async {
      answer = (_) => http.Response('{}', 500);
      await expectLater(shared(), throwsA(isA<AppException>()));
      answer = (_) => http.Response('{"data":[{"entry":{}}]}', 200);
      await expectLater(shared(), throwsA(isA<ParseException>()));
    });

    test('another account can not share it', () async {
      final reviews = service();
      final review = await reviews.load(2026);
      auth.account = 'u2';
      await expectLater(
        reviews.shareable(review),
        throwsA(isA<SessionExpiredException>()),
      );
    });
  });
}
