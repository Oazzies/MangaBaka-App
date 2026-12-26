import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/controllers/upcoming_controller.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_filter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'upcoming_fakes.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  UpcomingController make(FakeUpcomingHome home, {UpcomingData? initial}) {
    final c = UpcomingController(
      service: upcomingService(home),
      initial: initial,
    );
    addTearDown(c.dispose);
    return c;
  }

  test('the days up to the horizon arrive in one step', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      fullPage(100, '2099-01-20'),
      fullPage(200, '2099-02-10'),
      fullPage(300, '2099-03-10'),
    ]);
    final c = make(home);
    final shown = <int>{};
    c.addListener(() => shown.add(c.days.length));
    await c.start();

    // Two pages lie within the span; the rest are not asked for.
    expect(home.pageCalls, [1, 2]);
    expect(shown, {0, 2});
    expect(c.days.map((d) => d.day), [
      DateTime(2099, 1, 5),
      DateTime(2099, 1, 20),
    ]);
    expect(c.hasLater, isTrue);
  });

  test('starts from what Home loaded and hands back the whole', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      fullPage(100, '2099-01-20'),
      [work(500, day: '2099-01-25')],
    ]);
    final service = upcomingService(home);
    final initial = await service.first();
    home.pageCalls.clear();

    UpcomingData? kept;
    final c = UpcomingController(
      service: service,
      initial: initial,
      onLoaded: (data) => kept = data,
    );
    addTearDown(c.dispose);
    final loading = c.start();
    expect(c.firstLoad, isTrue);
    await loading;
    expect(home.pageCalls, [2, 3]);
    expect(c.days, hasLength(3));

    home.pageCalls.clear();
    final again = make(home, initial: kept);
    final opening = again.start();
    expect(again.days, hasLength(3));
    await opening;
    expect(home.pageCalls, isEmpty);
  });

  test("yesterday's calendar is not shown as today's", () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-01-01'), work(2, day: '2099-01-05')],
    ]);
    final known = await upcomingService(
      home,
    ).through(UpcomingData.empty, UpcomingController.spanDays + 5);
    home.today = DateTime(2099, 1, 2);

    final c = make(home, initial: known);
    await c.start();
    expect(c.days.map((d) => d.day), [DateTime(2099, 1, 5)]);
  });

  test('later releases extend the calendar', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      fullPage(100, '2099-02-10'),
      [work(500, day: '2099-02-20')],
    ]);
    final c = make(home, initial: await upcomingService(home).first());
    await c.start();
    expect(c.days, hasLength(1));

    await c.showLater();
    expect(c.days, hasLength(3));
    expect(c.hasLater, isFalse);
  });

  test('a gap longer than the span is skipped, not shown as nothing', () async {
    final c = make(
      FakeUpcomingHome([
        [work(1, day: '2099-01-05'), work(2, day: '2099-06-01')],
      ]),
    );
    await c.start();
    expect(c.days, hasLength(1));
    await c.showLater();
    expect(c.days, hasLength(2));
  });

  test('looking for later releases ends at the furthest day', () async {
    final c = make(
      FakeUpcomingHome([
        [work(1, day: '2099-01-05')],
      ]),
    );
    await c.start();
    await c.showLater();
    expect(c.days, hasLength(1));
    expect(c.hasLater, isFalse);
  });

  test('a failed first page is an error, a failed later one is not', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      fullPage(100, '2099-02-10'),
    ])..failPages = true;
    final c = make(home);
    await c.start();
    expect(c.errorKey, isNotNull);

    home.failPages = false;
    await c.retry();
    expect(c.errorKey, isNull);
    expect(c.days, hasLength(1));

    home.failPages = true;
    await c.showLater();
    expect(c.loadMoreFailed, isTrue);
    expect(c.errorKey, isNull);
    expect(c.days, hasLength(1));

    home.failPages = false;
    await c.retry();
    expect(c.loadMoreFailed, isFalse);
    expect(c.days, hasLength(2));
  });

  test('a refresh keeps the list until the new one is complete', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      fullPage(100, '2099-02-10'),
    ]);
    final c = make(home);
    await c.start();
    final counts = <int>[];
    c.addListener(() => counts.add(c.data.works.length));
    await c.refresh();
    expect(counts.toSet(), {50});
  });

  test('search and filters narrow together and clear together', () async {
    final c = make(
      FakeUpcomingHome([
        [
          work(1, publisher: 'Viz', isbn: '9781974700000'),
          work(2, publisher: 'Yen Press', medium: 'digital'),
          work(3, publisher: 'Yen Press'),
        ],
      ]),
    );
    await c.start();
    List<int?> shown() => [
      for (final d in c.days)
        for (final r in d.releases) r.work.seriesId,
    ];

    c.setQuery('yen');
    expect(shown(), [2, 3]);
    c.setFilter(const UpcomingFilter(formats: {'digital'}));
    expect(shown(), [2]);
    expect(c.options.publishers, {'Yen Press': 2, 'Viz': 1});

    c.clearSearch();
    expect(shown(), [1, 2, 3]);
    c.setQuery('978-1-9747-0000-0');
    expect(shown(), [1]);
  });
}
