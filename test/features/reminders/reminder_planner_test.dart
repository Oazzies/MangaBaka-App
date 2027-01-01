import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_rules.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_planner.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

import '../home/upcoming_fakes.dart';

final _today = DateTime(2099);

ReminderSeries _series(
  int id, {
  String state = 'reading',
  String rating = 'safe',
}) => ReminderSeries(
  id: '$id',
  state: state,
  title: 'Library title $id',
  contentRating: rating,
);

List<ReleaseReminder> _plan(
  List<SeriesWork> works,
  List<ReminderSeries> library, {
  ReminderRules rules = const ReminderRules(),
}) => ReminderPlanner.plan(
  works: works,
  library: {for (final s in library) s.id: s},
  rules: rules,
  from: _today,
);

Map<String, List<String>> _summary(List<ReleaseReminder> plan) => {
  for (final r in plan)
    '${r.id}': [
      for (final v in r.volumes)
        '${v.series.id} v${v.release.work.sequenceString}',
    ],
};

void main() {
  test('releases without a number are each their own', () {
    final plan = _plan(
      [
        work(1, series: 1, day: '2099-01-05', volume: ''),
        work(2, series: 1, day: '2099-01-20', volume: ''),
      ],
      [_series(1)],
    );
    expect(plan.map((r) => r.id), [20990105, 20990120]);
  });

  test('one reminder per day, at nine, the soonest first', () {
    final plan = _plan(
      [
        work(1, day: '2099-01-12'),
        work(2, day: '2099-01-05', volume: '7'),
        work(3, day: '2099-01-12', volume: '2'),
      ],
      [_series(1), _series(2), _series(3)],
    );
    expect(_summary(plan), {
      '20990105': ['2 v7'],
      '20990112': ['1 v1', '3 v2'],
    });
    expect(plan.map((r) => r.at), [
      DateTime(2099, 1, 5, 9),
      DateTime(2099, 1, 12, 9),
    ]);
    expect(ReleaseReminder.dayOfId(plan.first.id), DateTime(2099, 1, 5));
  });

  test('only the library, and only what is being read or paused', () {
    final states = {
      1: 'reading',
      2: 'rereading',
      3: 'paused',
      4: 'plan_to_read',
      5: 'completed',
      6: 'dropped',
      7: 'considering',
      8: 'on_hold',
    };
    final plan = _plan(
      [for (var i = 1; i <= 9; i++) work(i)],
      [for (final e in states.entries) _series(e.key, state: e.value)],
    );
    expect(_summary(plan), {
      '20990101': ['1 v1', '2 v1', '3 v1', '8 v1'],
    });
  });

  test('a series\' own switch wins from its library state', () {
    final plan = _plan(
      [work(1), work(2), work(3)],
      [_series(1), _series(2, state: 'dropped'), _series(3)],
      rules: const ReminderRules(seriesOn: {'2'}, seriesOff: {'3'}),
    );
    expect(_summary(plan), {
      '20990101': ['1 v1', '2 v1'],
    });
  });

  test('paper and digital on one day are one volume', () {
    final plan = _plan(
      [work(1, series: 5, medium: 'digital'), work(2, series: 5)],
      [_series(5)],
    );
    expect(plan.single.volumes.single.release.works.map((w) => w.id), [
      'w2',
      'w1',
    ]);
  });

  test('a volume with two dates is announced on the first only', () {
    final plan = _plan(
      [
        work(1, series: 5, day: '2099-01-12'),
        work(2, series: 5, day: '2099-01-05', medium: 'digital'),
      ],
      [_series(5)],
    );
    expect(_summary(plan), {
      '20990105': ['5 v1'],
    });
  });

  test('a volume that was already out is not announced again', () {
    final plan = _plan(
      [
        work(1, series: 5, day: '2098-12-30', medium: 'digital'),
        work(2, series: 5, day: '2099-01-12'),
        work(3, series: 5, day: '2099-01-12', volume: '2'),
      ],
      [_series(5)],
    );
    expect(_summary(plan), {
      '20990112': ['5 v2'],
    });
  });

  test('works without a day or a series are left out', () {
    final plan = _plan(
      [
        work(1, day: ''),
        work(2, day: '2099-01'),
        SeriesWork(
          id: 'loose',
          subTitle: '',
          countType: '',
          releaseDate: '2099-01-05',
          sequenceString: '1',
          pages: 0,
        ),
      ],
      [_series(1), _series(2)],
    );
    expect(plan, isEmpty);
  });

  test('ratings the content filter rules out are skipped', () {
    final plan = _plan(
      [work(1), work(2), work(3)],
      [
        _series(1, rating: 'Erotica'),
        _series(2, rating: 'Suggestive'),
        _series(3, rating: ''),
      ],
      rules: const ReminderRules(allowedRatings: {'safe', 'suggestive'}),
    );
    expect(_summary(plan), {
      '20990101': ['2 v1', '3 v1'],
    });
  });

  test('ratings with blurred covers keep their title to themselves', () {
    final plan = _plan(
      [work(1), work(2)],
      [_series(1, rating: 'Erotica'), _series(2)],
      rules: const ReminderRules(blurredRatings: {'erotica'}),
    );
    expect(plan.single.volumes.map((v) => v.hideTitle), [true, false]);
  });

  test('the release rows get the library\'s cover, rating and title', () {
    final data = _plan(
      [work(1)],
      [
        const ReminderSeries(
          id: '1',
          state: 'reading',
          title: 'Library title',
          coverUrl: fakeCover,
          contentRating: 'erotica',
        ),
      ],
    ).single.toUpcoming();
    final stub = data.stubSeries(data.works.single);
    expect(data.releases, hasLength(1));
    expect(stub.coverUrl, fakeCover);
    expect(stub.contentRating, 'erotica');
    expect(stub.title, 'Series 1');
  });
}
