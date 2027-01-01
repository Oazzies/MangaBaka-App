import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/home/services/home_extras_service.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';

import '../../support/fixtures.dart';
import '../stacks/fake_stack_service.dart';
import 'upcoming_fakes.dart';

Series feedSeries(int id) => Series.fromSimilarJson(Fixtures.seriesJson(id));

class FeedAuth extends Fake with ChangeNotifier implements ProfileAuthService {
  bool signedIn = false;
  String? id;

  @override
  bool get isLoggedIn => signedIn;

  @override
  MbProfile? get cachedProfile =>
      id == null ? null : MbProfile(id: id!, role: 'user', scopes: const []);

  void emit() => notifyListeners();
}

class FeedHome extends Fake implements HomeService {
  int risingCalls = 0;
  bool failRails = false;
  final trendingHolds = <String?, Completer<List<Series>>>{};
  bool disposed = false;
  Completer<ForYouReadiness?>? readinessHold;
  bool forYouStarted = false;

  @override
  Future<ForYouReadiness?> fetchForYouReadiness({bool throwOnError = false}) =>
      readinessHold?.future ?? Future.value(null);

  int topGenreCalls = 0;

  @override
  Future<List<Series>> fetchForYou({
    int limit = 20,
    bool throwOnError = false,
  }) async => [feedSeries(1)];

  @override
  Future<List<Series>?> fetchTrending({
    String? type,
    int windowDays = 7,
    int limit = 20,
  }) async {
    final hold = trendingHolds[type];
    if (hold != null) return hold.future;
    return failRails ? null : [feedSeries(2)];
  }

  @override
  Future<List<Series>?> fetchRising({
    int limit = 20,
    int windowDays = 7,
  }) async {
    risingCalls++;
    return failRails ? null : [feedSeries(3)];
  }

  @override
  Future<List<Series>> fetchHiddenGems({int limit = 20}) async => const [];

  @override
  Future<List<Series>> fetchNewReleases({int limit = 20}) async => const [];

  @override
  Future<List<TopGenreRail>> fetchTopGenreRails({int genres = 3}) async {
    topGenreCalls++;
    return const [];
  }

  Completer<void>? upcomingHold;
  bool failUpcoming = false;
  int upcomingCalls = 0;
  List<SeriesWork> upcoming = [work(1)];

  @override
  Future<PagedList<SeriesWork>> fetchUpcomingPage(
    int page, {
    int limit = 50,
    int days = 365,
  }) async {
    upcomingCalls++;
    if (failUpcoming) throw Exception('offline');
    await upcomingHold?.future;
    return PagedList(upcoming, hasNext: false, total: upcoming.length);
  }

  @override
  Future<List<UpcomingSeries>> fetchUpcomingSeries(List<String> ids) async => [
    for (final id in ids) seriesInfo(int.parse(id)),
  ];

  @override
  void dispose() => disposed = true;
}

class FeedExtras extends Fake implements HomeExtrasService {
  bool fail = false;
  final calls = <String>[];
  BecauseYouRead because = (seed: null, series: const []);

  T? _answer<T>(String call, T value) {
    calls.add(call);
    return fail ? null : value;
  }

  @override
  Future<List<Publisher>?> publishers() async =>
      _answer('publishers', [Publisher(id: '35', name: 'Shueisha')]);

  @override
  Future<({List<StackSummary> items, bool featured})?> stacks() async {
    final page = await FakeStacksService().browse();
    return _answer('stacks', (items: page.items, featured: true));
  }

  @override
  Future<List<StackSummary>?> followedStacks() async =>
      _answer('followedStacks', const []);

  @override
  Future<List<News>?> latestNews() async => _answer('news', const []);

  @override
  Future<BecauseYouRead?> becauseYouRead() async => _answer('because', because);
}

class _Dao extends Fake implements LibraryEntriesDao {
  final Set<String> ids;
  _Dao(this.ids);

  @override
  Future<Map<String, String>> libraryCoversFor(Iterable<String> asked) async =>
      {
        for (final id in asked)
          if (ids.contains(id)) id: '',
      };
}

class _Database extends Fake implements AppDatabase {
  @override
  final LibraryEntriesDao libraryEntriesDao;
  _Database(this.libraryEntriesDao);
}

class FeedLibrary extends Fake implements LibraryService {
  @override
  final AppDatabase database;

  @override
  final ValueNotifier<LibrarySyncStatus> syncStatus = ValueNotifier(
    const LibrarySyncStatus(),
  );

  /// [ids] is read on every lookup, so a test can change the library.
  FeedLibrary(Set<String> ids) : database = _Database(_Dao(ids));
}
