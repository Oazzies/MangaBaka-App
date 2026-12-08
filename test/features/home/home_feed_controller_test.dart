import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

import '../../support/fixtures.dart';

Series _series(int id) => Series.fromSimilarJson(Fixtures.seriesJson(id));

class _Auth extends Fake with ChangeNotifier implements ProfileAuthService {
  bool signedIn = false;
  String? id;

  @override
  bool get isLoggedIn => signedIn;

  @override
  MbProfile? get cachedProfile =>
      id == null ? null : MbProfile(id: id!, role: 'user', scopes: const []);

  void emit() => notifyListeners();
}

class _Home extends Fake implements HomeService {
  int risingCalls = 0;
  final trendingHolds = <String?, Completer<List<Series>>>{};
  bool disposed = false;
  Completer<ForYouReadiness?>? readinessHold;
  bool forYouStarted = false;

  @override
  Future<ForYouReadiness?> fetchForYouReadiness({bool throwOnError = false}) =>
      readinessHold?.future ?? Future.value(null);

  @override
  Future<List<Series>> fetchForYou({
    int limit = 20,
    bool throwOnError = false,
  }) async => [_series(1)];

  @override
  Future<List<Series>> fetchTrending({
    String? type,
    int windowDays = 7,
    int limit = 20,
  }) => trendingHolds[type]?.future ?? Future.value([_series(2)]);

  @override
  Future<List<Series>> fetchRising({int limit = 20, int windowDays = 7}) async {
    risingCalls++;
    return [_series(3)];
  }

  @override
  Future<List<Series>> fetchHiddenGems({int limit = 20}) async => const [];

  @override
  Future<List<Series>> fetchNewReleases({int limit = 20}) async => const [];

  @override
  Future<List<TopGenreRail>> fetchTopGenreRails({int genres = 3}) async =>
      const [];

  @override
  Future<List<SeriesWork>> fetchUpcomingWorks({
    int page = 1,
    int perPage = 25,
  }) async => const [];

  @override
  void dispose() => disposed = true;
}

class _Publishers extends Fake implements PublisherSearchService {
  bool fail = false;
  int calls = 0;

  @override
  Future<List<Publisher>> searchPublishers({
    String? query,
    int? page,
    int? limit,
    String? sortBy,
  }) async {
    calls++;
    if (fail) throw Exception('offline');
    return [Publisher(id: '35', name: 'Shueisha')];
  }
}

void main() {
  late _Auth auth;
  late _Home home;

  setUp(() async {
    await resetServiceLocator();
    auth = _Auth();
    home = _Home();
    getIt.registerSingleton<ProfileAuthService>(auth);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('auth notifications that keep the same user do not reload', () async {
    auth
      ..signedIn = true
      ..id = 'u1';
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    final calls = home.risingCalls;

    auth.emit();
    await settle();
    expect(home.risingCalls, calls);

    auth.signedIn = false;
    auth.id = null;
    auth.emit();
    await settle();
    expect(home.risingCalls, calls + 1);
    feed.dispose();
  });

  test('the readiness probe does not hold back the other rails', () async {
    home.readinessHold = Completer();
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();

    expect(home.risingCalls, 1);
    home.readinessHold!.complete(null);
    await settle();
    expect(feed.loadingRails, isFalse);
    feed.dispose();
  });

  test('a slower earlier trending answer never replaces a newer one', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    home.trendingHolds['manga'] = Completer();

    feed.setTrendingType('manga');
    feed.setTrendingType('novel');
    await settle();
    home.trendingHolds['manga']!.complete([_series(99)]);
    await settle();

    expect(feed.trending.map((s) => s.id), [_series(2).id]);
    expect(feed.loadingTrending, isFalse);
    feed.dispose();
  });

  test('publishers load once per refresh and survive a failed one', () async {
    final search = _Publishers();
    final feed = HomeFeedController(
      auth: auth,
      home: home,
      publisherSearch: search,
    )..start();
    await settle();
    expect(feed.publishers.single.name, 'Shueisha');

    search.fail = true;
    await feed.refresh();
    expect(search.calls, 2);
    expect(feed.publishers.single.name, 'Shueisha');
    feed.dispose();
  });

  test('disposing closes the service only when it created it', () {
    HomeFeedController(auth: auth, home: home).dispose();
    expect(home.disposed, isFalse);
  });
}
