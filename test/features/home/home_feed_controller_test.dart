import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'upcoming_fakes.dart';

import 'home_feed_fakes.dart';

void main() {
  late FeedAuth auth;
  late FeedHome home;

  setUp(() async {
    await resetServiceLocator();
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    auth = FeedAuth();
    home = FeedHome();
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
    home.trendingHolds['manga']!.complete([feedSeries(99)]);
    await settle();

    expect(feed.trending.map((s) => s.id), [feedSeries(2).id]);
    expect(feed.loadingTrending, isFalse);
    feed.dispose();
  });

  test('a section that fails to refresh keeps what it shows', () async {
    final extras = FeedExtras();
    final feed = HomeFeedController(auth: auth, home: home, extras: extras)
      ..start();
    await settle();
    expect(feed.publishers.single.name, 'Shueisha');

    extras.fail = true;
    await feed.refresh();
    expect(extras.calls.where((c) => c == 'publishers'), hasLength(2));
    expect(feed.publishers.single.name, 'Shueisha');
    feed.dispose();
  });

  test('every section is revealed in the same update', () async {
    home.upcomingHold = Completer();
    final shown = <int>[];
    final feed = HomeFeedController(
      auth: auth,
      home: home,
      extras: FeedExtras(),
      onStacksShown: shown.addAll,
    )..start();
    await settle();

    expect(feed.isWaiting(HomeSection.publishers), isTrue);
    expect(feed.stacks, isEmpty);
    expect(feed.trending, isEmpty);
    expect(feed.publishers, isEmpty);

    home.upcomingHold!.complete();
    await settle();
    expect(feed.isWaiting(HomeSection.publishers), isFalse);
    expect(feed.stacks, isNotEmpty);
    expect(shown, feed.stacks.map((s) => s.id));
    expect(feed.trending, isNotEmpty);
    expect(feed.publishers, isNotEmpty);
    expect(feed.upcoming.coverFor(feed.upcoming.works.single), isNotNull);
    feed.dispose();
  });

  test('a longer calendar is kept, a shorter one is not', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    feed.keepUpcoming(UpcomingData(works: [work(1), work(2)]));
    expect(feed.upcoming.works, hasLength(2));
    feed.keepUpcoming(UpcomingData(works: [work(1)]));
    expect(feed.upcoming.works, hasLength(2));
    feed.dispose();
  });

  test("a new day's calendar replaces a longer one of the day before", () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    final before = DateTime.now().subtract(const Duration(days: 1));
    feed.keepUpcoming(
      UpcomingData(works: [work(1), work(2)], loadedAt: before),
    );
    feed.keepUpcoming(
      UpcomingData(works: [work(3)], loadedAt: DateTime.now()),
    );
    expect(feed.upcoming.works.map((w) => w.id), ['w3']);
    feed.dispose();
  });

  test('a type that cannot load never shows the results of another', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    expect(feed.trending, hasLength(1));

    home.failRails = true;
    feed.setTrendingType('manhwa');
    final refreshed = feed.refresh();
    expect(feed.loadingTrending, isTrue);
    await refreshed;
    expect(feed.trending, isEmpty);
    expect(feed.loadingTrending, isFalse);
    feed.dispose();
  });

  test('a rail that fails to refresh keeps what it shows', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    expect(feed.rising, hasLength(1));

    home.failRails = true;
    await feed.refresh();
    expect(feed.rising, hasLength(1));
    expect(feed.trending, hasLength(1));
    feed.dispose();
  });

  test('a failed refresh keeps the upcoming releases on screen', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    expect(feed.upcoming.works, hasLength(1));

    home.failUpcoming = true;
    await feed.refresh();
    expect(feed.upcoming.works, hasLength(1));
    feed.dispose();
  });

  test('trying again loads only what failed', () async {
    final extras = FeedExtras()..fail = true;
    home.failRails = true;
    final feed = HomeFeedController(auth: auth, home: home, extras: extras)
      ..start();
    await settle();
    expect(feed.hasFailed(HomeSection.trending), isTrue);
    expect(feed.hasFailed(HomeSection.publishers), isTrue);
    expect(feed.hasFailed(HomeSection.upcoming), isFalse);
    final pages = home.upcomingCalls;

    home.failRails = false;
    extras.fail = false;
    expect(await feed.retryFailed(), isTrue);
    expect(feed.trending, isNotEmpty);
    expect(feed.rising, isNotEmpty);
    expect(feed.publishers, isNotEmpty);
    expect(feed.hasFailed(HomeSection.trending), isFalse);
    expect(home.upcomingCalls, pages);

    expect(await feed.retryFailed(), isTrue);
    expect(home.risingCalls, 2);
    feed.dispose();
  });

  test('trying again waits for the load that is still running', () async {
    home
      ..failRails = true
      ..upcomingHold = Completer();
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();

    home.failRails = false;
    final retried = feed.retryFailed();
    await settle();
    expect(home.risingCalls, 1);
    home.upcomingHold!.complete();
    expect(await retried, isTrue);
    expect(home.risingCalls, 2);
    expect(feed.trending, isNotEmpty);
    feed.dispose();
  });

  test('trying again that fails again says so', () async {
    home.failUpcoming = true;
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    expect(await feed.retryFailed(), isFalse);
    expect(feed.hasFailed(HomeSection.upcoming), isTrue);
    expect(feed.hasFailed(HomeSection.yourWeek), isFalse, reason: 'signed out');
    feed.dispose();
  });

  test('a filter that failed is no longer failed once one loads', () async {
    final feed = HomeFeedController(auth: auth, home: home)..start();
    await settle();
    home.failRails = true;
    feed.setTrendingType('novel');
    await settle();
    expect(feed.hasFailed(HomeSection.trending), isTrue);

    home.failRails = false;
    feed.setTrendingType('manga');
    await settle();
    expect(feed.hasFailed(HomeSection.trending), isFalse);
    feed.dispose();
  });

  test('disposing closes the service only when it created it', () {
    HomeFeedController(auth: auth, home: home).dispose();
    expect(home.disposed, isFalse);
  });
}
