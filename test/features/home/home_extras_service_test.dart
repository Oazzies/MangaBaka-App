import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/home/services/home_extras_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';

import '../../support/fixtures.dart';
import '../stacks/fake_stack_service.dart';
import '../stacks/stack_fixtures.dart';

class _Auth extends Fake with ChangeNotifier implements ProfileAuthService {
  @override
  bool isLoggedIn = true;
  bool stackScopes = true;

  @override
  bool hasScopes(Iterable<String> scopes) => stackScopes;
}

class _Library extends Fake implements LibraryService {
  final List<LibraryEntry> entries;
  _Library(this.entries);

  @override
  Stream<List<LibraryEntry>> watchEntriesFromDb() => Stream.value(entries);
}

class _Series extends Fake implements SeriesService {
  final Map<String, List<Series>> liked = {};
  final asked = <String>[];

  @override
  Future<List<Series>> fetchSeriesReadersAlsoLike(String seriesId) async {
    asked.add(seriesId);
    return liked[seriesId] ?? const [];
  }
}

class _News extends Fake implements NewsService {
  int? limit;
  bool fail = false;

  @override
  Future<List<News>> fetchNews({
    int page = 1,
    int limit = 10,
    NewsKind? kind,
  }) async {
    this.limit = limit;
    if (fail) throw TimeoutException('offline');
    return [for (final json in Fixtures.newsList(limit)) News.fromJson(json)];
  }
}

class _Stacks extends FakeStacksService {
  bool hasFeatured = true;
  int followedCalls = 0;

  static StackSummary _stack(int id) =>
      StackSummary.fromJson(stackSummaryJson(id: id));

  @override
  Future<PagedList<StackSummary>> browse({
    int page = 1,
    int limit = 24,
    bool featured = false,
  }) async => PagedList([
    if (!featured || hasFeatured) _stack(featured ? 1 : 2),
  ], hasNext: false);

  @override
  Future<PagedList<StackSummary>> followed({
    int page = 1,
    int limit = 24,
  }) async {
    followedCalls++;
    return PagedList([_stack(3)], hasNext: false);
  }
}

LibraryEntry _entry(int id, {String state = 'reading', int? rating = 90}) =>
    LibraryEntry(
      id: 'e$id',
      state: state,
      rating: rating,
      updatedAt: DateTime(2026, 9, id),
      createdAt: DateTime(2025),
      series: Series.fromJson({...Fixtures.seriesJson(id), 'id': id}),
    );

Series _found(int id) =>
    Series.fromSimilarJson({...Fixtures.seriesJson(id), 'id': id});

void main() {
  late _Auth auth;
  late _Series series;

  setUp(() {
    auth = _Auth();
    series = _Series();
  });

  HomeExtrasService withLibrary(List<LibraryEntry> entries, {DateTime? now}) =>
      HomeExtrasService(
        auth: auth,
        library: _Library(entries),
        series: series,
        now: () => now ?? DateTime(1970),
      );

  List<Series> found(int from) => [
    for (var i = from; i < from + 6; i++) _found(i),
  ];

  group('because you read', () {
    test('starts from a series the user read and liked', () async {
      series.liked['3'] = found(100);
      final extras = withLibrary([
        _entry(3),
        _entry(4, rating: 20),
        _entry(5, state: 'plan_to_read'),
        _entry(6, state: 'dropped'),
      ]);
      final because = await extras.becauseYouRead();
      expect(because!.seed!.id, '3');
      expect(because.series, hasLength(6));
      expect(series.asked, ['3']);
    });

    test('leaves out what is in the library already', () async {
      series.liked['3'] = [_found(4), ...found(100)];
      final because = await withLibrary([
        _entry(3),
        _entry(4, state: 'dropped'),
      ]).becauseYouRead();
      expect(because!.series.map((s) => s.id), isNot(contains('4')));
    });

    test('a series with too little to show gives way to the next', () async {
      series.liked
        ..['5'] = [_found(100)]
        ..['4'] = found(200);
      final because = await withLibrary([
        _entry(5),
        _entry(4),
        _entry(3),
      ]).becauseYouRead();
      expect(because!.seed!.id, '4');
      expect(series.asked, ['5', '4']);
    });

    test('takes another series the next day', () async {
      series.liked
        ..['5'] = found(100)
        ..['4'] = found(200);
      final entries = [_entry(5), _entry(4)];
      final seeds = [
        for (final day in [1, 2, 3])
          (await withLibrary(
            entries,
            now: DateTime(1970, 1, day, 23),
          ).becauseYouRead())!.seed!.id,
      ];
      expect(seeds, ['5', '4', '5']);
    });

    test('is empty signed out and with an unread library', () async {
      auth.isLoggedIn = false;
      expect((await withLibrary([_entry(3)]).becauseYouRead())!.seed, isNull);
      auth.isLoggedIn = true;
      expect((await withLibrary(const []).becauseYouRead())!.series, isEmpty);
      expect(series.asked, isEmpty);
    });
  });

  group('news', () {
    test("is the start of the News tab's first page", () async {
      final news = _News();
      final list = await HomeExtrasService(auth: auth, news: news).latestNews();
      expect(news.limit, AppConstants.defaultPageLimit);
      expect(list, hasLength(10));
    });

    test('is null, not empty, when it fails', () async {
      final news = _News()..fail = true;
      expect(
        await HomeExtrasService(auth: auth, news: news).latestNews(),
        null,
      );
    });
  });

  group('stacks', () {
    test('fall back to the newest when nothing is featured', () async {
      final stacks = _Stacks();
      final extras = HomeExtrasService(auth: auth, stacks: stacks);
      expect((await extras.stacks())!.featured, isTrue);
      stacks.hasFeatured = false;
      final newest = (await extras.stacks())!;
      expect(newest.featured, isFalse);
      expect(newest.items.single.id, 2);
    });

    test('followed ones are asked for only with the scope to', () async {
      final stacks = _Stacks();
      final extras = HomeExtrasService(auth: auth, stacks: stacks);
      expect((await extras.followedStacks())!.single.id, 3);

      auth.stackScopes = false;
      expect(await extras.followedStacks(), isEmpty);
      auth.isLoggedIn = false;
      expect(await extras.followedStacks(), isEmpty);
      expect(stacks.followedCalls, 1);
    });
  });
}
