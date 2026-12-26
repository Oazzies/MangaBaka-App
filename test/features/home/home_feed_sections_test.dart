import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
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

  group('the layout', () {
    late HomeLayout layout;
    late FeedExtras extras;

    HomeFeedController start() => HomeFeedController(
      auth: auth,
      home: home,
      extras: extras,
      layout: () => layout,
    )..start();

    setUp(() {
      layout = HomeLayout.initial;
      extras = FeedExtras();
    });

    test('a hidden section is not loaded until it is shown', () async {
      layout = layout.toggled(HomeSection.publishers);
      final feed = start();
      await settle();
      expect(extras.calls, isNot(contains('publishers')));

      layout = HomeLayout.initial;
      extras.calls.clear();
      final rising = home.risingCalls;
      final change = feed.layoutChanged();
      expect(feed.isWaiting(HomeSection.publishers), isTrue);
      expect(feed.isWaiting(HomeSection.stacks), isFalse);
      await change;
      expect(extras.calls, ['publishers']);
      expect(home.risingCalls, rising, reason: 'the rest is already there');
      expect(feed.publishers, isNotEmpty);
      feed.dispose();
    });

    test('hiding or moving a section asks the server for nothing', () async {
      final feed = start();
      await settle();
      extras.calls.clear();
      var updates = 0;
      feed.addListener(() => updates++);

      layout = layout.toggled(HomeSection.news);
      await feed.layoutChanged();
      expect(extras.calls, isEmpty);
      expect(updates, 1);
      feed.dispose();
    });

    test('a section shown during the first load joins that load', () async {
      home.upcomingHold = Completer();
      layout = layout.toggled(HomeSection.publishers);
      final feed = start();
      await settle();

      layout = HomeLayout.initial;
      final change = feed.layoutChanged();
      home.upcomingHold!.complete();
      await change;
      expect(feed.publishers, isNotEmpty);
      expect(feed.upcoming.works, isNotEmpty);
      expect(feed.loadingRails, isFalse);
      feed.dispose();
    });
  });

  group('sections of the account', () {
    late FeedExtras extras;

    setUp(() {
      extras = FeedExtras()
        ..because = (seed: feedSeries(8), series: [feedSeries(9)]);
      auth
        ..signedIn = true
        ..id = 'u1';
    });

    test('hold a place only when they were filled last time', () async {
      home.upcomingHold = Completer();
      final first = HomeFeedController(auth: auth, home: home, extras: extras)
        ..start();
      expect(first.isWaiting(HomeSection.topGenres), isTrue);
      expect(first.isWaiting(HomeSection.becauseYouRead), isFalse);
      home.upcomingHold!.complete();
      await settle();
      expect(first.because.series, isNotEmpty);
      first.dispose();

      home.upcomingHold = Completer();
      final second = HomeFeedController(auth: auth, home: home, extras: extras)
        ..start();
      expect(second.isWaiting(HomeSection.becauseYouRead), isTrue);
      expect(second.isWaiting(HomeSection.followedStacks), isFalse);
      home.upcomingHold!.complete();
      await settle();
      second.dispose();
    });

    test('leave with the account, before anything new arrives', () async {
      final feed = HomeFeedController(auth: auth, home: home, extras: extras)
        ..start();
      await settle();
      expect(feed.because.series, isNotEmpty);

      auth
        ..signedIn = false
        ..id = null
        ..emit();
      expect(feed.because.series, isEmpty);
      expect(feed.isWaiting(HomeSection.topGenres), isFalse);
      expect(feed.trending, isNotEmpty);

      await settle();
      extras.because = (seed: null, series: const []);
      auth
        ..signedIn = true
        ..id = 'u2'
        ..emit();
      expect(feed.isWaiting(HomeSection.topGenres), isTrue);
      await settle();
      feed.dispose();
    });

    for (final duringLoad in [false, true]) {
      test('fill in once the first library sync ends, '
          '${duringLoad ? 'while' : 'after'} Home loads', () async {
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        home.upcoming = [
          work(2, day: tomorrow.toIso8601String().substring(0, 10)),
        ];
        final found = extras.because;
        extras.because = (seed: null, series: const []);
        final owned = <String>{};
        final library = FeedLibrary(owned)
          ..syncStatus.value = const LibrarySyncStatus(isSyncing: true);
        final feed = HomeFeedController(
          auth: auth,
          home: home,
          extras: extras,
          library: library,
        );
        final hold = Completer<ForYouReadiness?>();
        if (duringLoad) home.readinessHold = hold;
        feed.start();
        await settle();
        expect(feed.loadingRails, duringLoad);
        expect(feed.yourWeek, isEmpty);
        final rising = home.risingCalls;

        extras.because = found;
        owned.add('2');
        library.syncStatus.value = const LibrarySyncStatus();
        hold.complete(null);
        await settle();
        await settle();
        expect(feed.yourWeek.map((r) => r.work.id), ['w2']);
        expect(feed.because.series, isNotEmpty);
        expect(home.risingCalls, rising, reason: 'the rest is already there');
        feed.dispose();
      });
    }

    test('this week holds the library releases of the next days', () async {
      final now = DateTime.now();
      String day(int days) => DateTime(
        now.year,
        now.month,
        now.day + days,
      ).toIso8601String().substring(0, 10);
      home.upcoming = [
        work(1, day: day(1)),
        work(2, day: day(2)),
        work(3, day: day(30)),
      ];
      final feed = HomeFeedController(
        auth: auth,
        home: home,
        extras: extras,
        library: FeedLibrary({'2', '3'}),
      )..start();
      await settle();
      expect(feed.yourWeek.map((r) => r.work.id), ['w2']);
      expect(feed.upcoming.works, hasLength(3));
      feed.dispose();
    });
  });
}
