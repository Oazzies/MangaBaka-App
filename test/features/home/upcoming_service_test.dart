import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_feed_fakes.dart';
import 'upcoming_fakes.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  test('a work without its own image already has its series cover', () async {
    final home = FakeUpcomingHome([
      [work(1), work(2, image: 'https://cdn.example/own.jpg')],
    ]);
    final data = await upcomingService(home).first();

    expect(data.coverFor(data.works.first), fakeCover);
    expect(data.coverFor(data.works.last), 'https://cdn.example/own.jpg');
    expect(home.seriesCalls, [
      ['1', '2'],
    ]);
  });

  test('a further page looks up only the series it adds', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-01'),
      [work(900, series: 1, volume: '2'), work(901, series: 77)],
    ]);
    final service = upcomingService(home);
    final data = await service.next(await service.first());

    expect(home.pageCalls, [1, 2]);
    expect(home.seriesCalls.last, ['77']);
    expect(data.hasMore, isFalse);
    expect(data.works.every((w) => data.coverFor(w) != null), isTrue);
  });

  test(
    'a failed series lookup keeps the works and is asked for again',
    () async {
      final home = FakeUpcomingHome([
        fullPage(1, '2099-01-01'),
        [work(901, series: 77)],
      ])..failSeries = true;
      final service = upcomingService(home);
      final first = await service.first();
      expect(first.works, hasLength(50));
      expect(first.coverFor(first.works.first), isNull);

      home.failSeries = false;
      final next = await service.next(first);
      expect(next.works.every((w) => next.coverFor(w) != null), isTrue);
    },
  );

  test('a series the content preference rules out is not listed', () async {
    await SettingsManager().setContentPreferences(['safe']);
    final home = FakeUpcomingHome(
      [
        [work(1), work(2), work(3)],
      ],
      known: {
        '1': seriesInfo(1),
        '2': seriesInfo(2, rating: 'erotica'),
      },
    );
    final data = await upcomingService(home).first();

    expect(data.works.map((w) => w.seriesId), [1, 3]);
  });

  test('a page the API repeats adds nothing twice', () async {
    final page = fullPage(1, '2099-01-01');
    final service = upcomingService(FakeUpcomingHome([page, page]));
    final data = await service.next(await service.first());
    expect(data.works, hasLength(50));
  });

  test('through a day asks for every page it takes, and once', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-02'),
      fullPage(101, '2099-01-05'),
      [for (var i = 0; i < 30; i++) work(201 + i, day: '2099-01-20')],
      fullPage(301, '2099-04-01'),
    ]);
    final service = upcomingService(home);
    final first = await service.first();
    final week = await service.through(first, 7);
    expect(week.works, hasLength(100));
    expect(week.reaches(DateTime(2099, 1, 8)), isTrue);
    expect(week.hasMore, isTrue);

    final month = await service.through(week, 30);
    expect(month.works, hasLength(130));
    expect(month.works.map((w) => w.id).toSet(), hasLength(130));
    expect(home.pageCalls, [1, 2, 3]);
    // The part-filled third page is asked for again, and only its new rows kept.
    final more = await service.next(month);
    expect(home.pageCalls.last, 3);
    expect(more.works, hasLength(150));
  });

  test('marks follow the library, also on works already loaded', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-01'),
      [work(900, day: '2099-01-20')],
    ]);
    final owned = {'2'};
    final service = UpcomingService(
      home: home,
      auth: FeedAuth()..signedIn = true,
      library: FeedLibrary(owned),
      now: () => home.today,
    );
    final first = await service.first();
    expect(first.libraryCovers.keys, ['2']);

    owned
      ..remove('2')
      ..add('1');
    final month = await service.through(first, 30);
    expect(home.pageCalls, [1, 2]);
    expect(month.libraryCovers.keys, ['1']);

    owned.add('3');
    final again = await service.through(month, 30);
    expect(home.pageCalls, [1, 2]);
    expect(again.libraryCovers.keys, unorderedEquals(['1', '3']));
  });

  test('a load that runs past midnight counts from the day it began', () async {
    final home = FakeUpcomingHome([
      [work(1)],
    ]);
    var now = DateTime(2099, 1, 1, 23, 59);
    final service = UpcomingService(
      home: home,
      auth: SignedOut(),
      now: () => now,
    );
    final loading = service.first();
    now = DateTime(2099, 1, 2, 0, 1);
    expect(service.isStale(await loading), isTrue);
  });

  group('once the day has turned', () {
    late FakeUpcomingHome home;
    late UpcomingService service;
    late UpcomingData yesterday;

    setUp(() async {
      home = FakeUpcomingHome([
        [for (var i = 0; i < 30; i++) work(1 + i, day: '2099-01-01')],
        [for (var i = 0; i < 70; i++) work(101 + i, day: '2099-01-02')],
      ]);
      service = upcomingService(home);
      yesterday = await service.first();
      home.today = DateTime(2099, 1, 2);
    });

    void expectAllOfToday(UpcomingData data) {
      expect(data.works, hasLength(70));
      expect(data.works.map((w) => w.releaseDate).toSet(), {'2099-01-02'});
    }

    test('the calendar skips no release that moved up', () async {
      expectAllOfToday(await service.through(yesterday, 30));
    });

    test('a further page skips none either', () async {
      expectAllOfToday(await service.next(yesterday));
    });
  });

  test('nothing released soon is still complete', () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-05-01')],
    ]);
    final service = upcomingService(home);
    final week = await service.through(UpcomingData.empty, 7);
    expect(week.works, isEmpty);
    expect(week.reaches(DateTime(2099, 1, 8)), isTrue);
    expect(week.reaches(DateTime(2099, 5)), isFalse);
  });
}
