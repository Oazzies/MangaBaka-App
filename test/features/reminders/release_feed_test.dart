import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/reminders/services/release_feed.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:path/path.dart' as p;

import '../home/upcoming_fakes.dart';

void main() {
  late Directory folder;
  late File file;
  late DateTime now;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('release_feed');
    file = File(p.join(folder.path, 'feed.json'));
    now = DateTime(2099, 1, 1, 12);
  });
  tearDown(() => folder.delete(recursive: true));

  ReleaseFeed feed(FakeUpcomingHome home) =>
      ReleaseFeed(home: home, file: () async => file, now: () => now);

  List<String> ids(List<SeriesWork> works) => [for (final w in works) w.id];

  test('reads every page of the coming two months', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      [work(60, day: '2099-02-20'), work(61, day: '2099-06-01')],
    ]);
    final works = await feed(home).latest();
    expect(works, hasLength(51));
    expect(ids(works), contains('w60'));
    expect(home.pageCalls, [1, 2]);
  });

  test('asks once a day, also after a restart', () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-01-05', volume: '7', image: 'cover.jpg')],
    ]);
    final first = feed(home);
    await first.latest();
    await first.latest();
    final restarted = await feed(home).latest();
    expect(home.pageCalls, [1]);
    expect(restarted.single.seriesId, 1);
    expect(restarted.single.seriesTitle, 'Series 1');
    expect(restarted.single.sequenceString, '7');
    expect(restarted.single.releaseDate, '2099-01-05');
    expect(restarted.single.medium, 'paperback');
    expect(restarted.single.publisher, 'Viz');
    expect(restarted.single.imageUrl, 'cover.jpg');

    now = DateTime(2099, 1, 2);
    await first.latest();
    expect(home.pageCalls, [1, 1]);
  });

  // A print edition often follows the digital one by weeks.
  test('a day that has passed stays for three months', () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-01-05'), work(2, day: '2099-01-20')],
    ]);
    final subject = feed(home);
    await subject.latest();

    home.today = DateTime(2099, 4, 5);
    now = DateTime(2099, 4, 5, 12);
    expect(ids(await subject.latest()), ['w1', 'w2']);

    home.today = DateTime(2099, 4, 6);
    now = DateTime(2099, 4, 6, 12);
    expect(ids(await subject.latest()), ['w2']);
  });

  test('a moved or cancelled release replaces the old date', () async {
    final subject = feed(
      FakeUpcomingHome([
        [work(1, day: '2099-01-02'), work(2, day: '2099-01-20')],
      ]),
    );
    await subject.latest();

    now = DateTime(2099, 1, 10, 12);
    final later = feed(
      FakeUpcomingHome([
        [work(1, day: '2099-01-30')],
      ], today: DateTime(2099, 1, 10)),
    );
    final works = await later.latest();
    expect(works.single.releaseDate, '2099-01-30');
  });

  test('offline keeps the last copy and tries again', () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-01-05')],
    ]);
    final subject = feed(home);
    await subject.latest();

    now = DateTime(2099, 1, 2);
    home.failPages = true;
    expect(ids(await subject.latest()), ['w1']);
    home.failPages = false;
    await subject.latest();
    expect(home.pageCalls, [1, 1, 1]);
  });

  test('stops between two pages once nobody waits for it', () async {
    final home = FakeUpcomingHome([
      fullPage(1, '2099-01-05'),
      [work(60, day: '2099-02-20')],
    ]);
    final subject = feed(home);
    expect(await subject.latest(isWanted: () => false), isEmpty);
    expect(home.pageCalls, [1]);

    expect(await subject.latest(), hasLength(51));
  });

  test('everyone who asks during a start gets the stored copy', () async {
    await feed(
      FakeUpcomingHome([
        [work(1, day: '2099-01-05')],
      ]),
    ).latest();
    final subject = feed(FakeUpcomingHome([]));
    final both = await Future.wait([subject.stored(), subject.stored()]);
    expect(both.map(ids), [
      ['w1'],
      ['w1'],
    ]);
  });

  test('stored never asks the API, and survives a damaged file', () async {
    final home = FakeUpcomingHome([
      [work(1, day: '2099-01-05')],
    ]);
    expect(await feed(home).stored(), isEmpty);
    await file.writeAsString('{"works": [');
    expect(await feed(home).stored(), isEmpty);
    await file.writeAsString('{"loaded_at": "2099-01-01", "works": [{}]}');
    expect(await feed(home).stored(), isEmpty);
    expect(home.pageCalls, isEmpty);

    expect(ids(await feed(home).latest()), ['w1']);
  });
}
