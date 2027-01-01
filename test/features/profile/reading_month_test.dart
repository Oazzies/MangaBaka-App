import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';

import '../../support/activity_fixtures.dart';

ActivitySeriesCard _card(
  DateTime at, {
  (num?, num?)? chapter,
  (num?, num?)? volume,
  String? state,
  int series = 1,
}) {
  Map<String, dynamic>? change((num?, num?)? c) =>
      c == null ? null : {'from': c.$1, 'to': c.$2};
  return ActivityCard.tryParse(
        ActivityFixtures.seriesCard(
          series,
          started: at.toUtc().toIso8601String(),
          ended: at.toUtc().toIso8601String(),
          state: state == null ? null : {'from': 'completed', 'to': state},
          rating: null,
          progress: {'chapter': change(chapter), 'volume': change(volume)},
        ),
      )!
      as ActivitySeriesCard;
}

void main() {
  final day = DateTime(2026, 5, 10, 12);

  group('one series', () {
    num chaptersOf(List<ActivitySeriesCard> cards) => readingPerMonth(
      cards,
      first: DateTime(2026, 5),
      last: DateTime(2026, 5),
    ).fold(0, (sum, m) => sum + m.chapters);

    test('counts what was added, chapters and volumes apart', () {
      final months = readingPerMonth(
        [_card(day, chapter: (10, 14.5), volume: (null, 2))],
        first: DateTime(2026, 5),
        last: DateTime(2026, 5),
      );
      expect(months.single, (
        month: DateTime(2026, 5),
        chapters: 4.5,
        volumes: 2,
      ));
    });

    test('a correction takes back what was counted', () {
      expect(
        chaptersOf([
          _card(day, chapter: (0, 120)),
          _card(day.add(const Duration(days: 1)), chapter: (120, 112)),
        ]),
        112,
      );
    });

    test('a correction of what came with an import takes back nothing', () {
      expect(
        chaptersOf([
          _card(day, chapter: (120, 12)),
          _card(day.add(const Duration(days: 1)), chapter: (12, 15)),
        ]),
        3,
      );
    });

    test('clearing progress takes nothing back', () {
      for (final to in [0, null]) {
        expect(
          chaptersOf([
            _card(day, chapter: (180, 200)),
            _card(day.add(const Duration(days: 1)), chapter: (200, to)),
          ]),
          20,
        );
      }
    });

    test('starting a reread counts only what was read again', () {
      expect(
        chaptersOf([_card(day, chapter: (200, 5), state: 'rereading')]),
        5,
      );
      expect(
        chaptersOf([_card(day, chapter: (10, 20), state: 'rereading')]),
        10,
      );
    });

    test('a reread can start days after it was announced', () {
      expect(
        chaptersOf([
          // Newest first, as the log answers.
          _card(day.add(const Duration(days: 4)), chapter: (9, 8)),
          _card(day.add(const Duration(days: 3)), chapter: (5, 9)),
          _card(day.add(const Duration(days: 2)), chapter: (200, 5)),
          _card(day, state: 'rereading'),
        ]),
        8,
      );
    });

    test('a reread can be announced while finishing', () {
      expect(
        chaptersOf([
          _card(day, chapter: (190, 200), state: 'rereading'),
          _card(day.add(const Duration(days: 1)), chapter: (200, 5)),
          _card(day.add(const Duration(days: 2)), chapter: (5, 8)),
          _card(day.add(const Duration(days: 3)), chapter: (8, 7)),
        ]),
        17,
      );
    });

    test('a slip that is put right counts only what was added', () {
      for (final slip in [12, 0, null]) {
        expect(
          chaptersOf([
            _card(day, chapter: (110, 120)),
            _card(day.add(const Duration(days: 1)), chapter: (120, slip)),
            _card(day.add(const Duration(days: 2)), chapter: (slip, 122)),
          ]),
          12,
          reason: 'slipped to $slip',
        );
      }
    });

    test('reading on after clearing counts from there', () {
      expect(
        chaptersOf([
          _card(day, chapter: (180, 200)),
          _card(day.add(const Duration(days: 1)), chapter: (200, 0)),
          _card(day.add(const Duration(days: 2)), chapter: (0, 3)),
        ]),
        23,
      );
    });

    test('a reread that was called off restarts nothing', () {
      expect(
        chaptersOf([
          _card(day, state: 'rereading'),
          _card(day.add(const Duration(days: 1)), state: 'completed'),
          _card(day.add(const Duration(days: 2)), chapter: (200, 190)),
        ]),
        0,
      );
    });

    test('a card without progress reads as nothing', () {
      expect(chaptersOf([_card(day)]), 0);
    });
  });

  group('readingPerMonth', () {
    List<(int, num)> chapters(List<ReadingMonth> months) => [
      for (final m in months) (m.month.month, m.chapters),
    ];

    test('puts every card in its local month, empty months included', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2026, 2, 1, 0, 5), chapter: (0, 3)),
          _card(DateTime(2026, 2, 28, 23, 55), chapter: (3, 10)),
          _card(DateTime(2026, 4, 2), chapter: (10, 11)),
        ],
        first: DateTime(2026, 2),
        last: DateTime(2026, 5),
      );
      expect(chapters(months), [(2, 10), (3, 0), (4, 1), (5, 0)]);
    });

    test('starts at the first month with reading', () {
      final months = readingPerMonth(
        [_card(DateTime(2026, 11, 3), volume: (0, 2))],
        first: DateTime(2026, 2),
        last: DateTime(2027, 1),
      );
      expect(months.map((m) => (m.month.year, m.month.month, m.volumes)), [
        (2026, 11, 2),
        (2026, 12, 0),
        (2027, 1, 0),
      ]);
    });

    test('leaves out cards before and after the range', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2025, 12, 31, 23), chapter: (0, 50)),
          _card(DateTime(2026, 1, 1, 1), chapter: (50, 51)),
          _card(DateTime(2026, 2, 1, 1), chapter: (51, 90)),
        ],
        first: DateTime(2026),
        last: DateTime(2026),
      );
      expect(chapters(months), [(1, 1)]);
    });

    test('a later correction comes off the month it was counted in', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2026, 1, 9), chapter: (0, 100)),
          _card(DateTime(2026, 2, 9), chapter: (100, 110)),
          _card(DateTime(2026, 2, 20), chapter: (110, 60)),
        ],
        first: DateTime(2026),
        last: DateTime(2026, 2),
      );
      expect(chapters(months), [(1, 60), (2, 0)]);
    });

    test('starting over months later leaves what was read alone', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2026, 5, 10), chapter: (0, 200)),
          _card(DateTime(2026, 9, 10), chapter: (200, 1)),
          _card(DateTime(2026, 9, 11), chapter: (1, 12)),
        ],
        first: DateTime(2026, 5),
        last: DateTime(2026, 9),
      );
      expect(months.map((m) => m.chapters), [200, 0, 0, 0, 11]);
    });

    test('a slip that is put right later leaves its months as they were', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2026, 1, 9), chapter: (0, 100)),
          _card(DateTime(2026, 3, 9), chapter: (100, 10)),
          _card(DateTime(2026, 3, 10), chapter: (10, 101)),
        ],
        first: DateTime(2026),
        last: DateTime(2026, 3),
      );
      expect(chapters(months), [(1, 100), (2, 0), (3, 1)]);
    });

    test('a correction leaves other series alone', () {
      final months = readingPerMonth(
        [
          _card(day, chapter: (0, 100)),
          _card(day, chapter: (120, 12), series: 2),
        ],
        first: DateTime(2026, 5),
        last: DateTime(2026, 5),
      );
      expect(chapters(months), [(5, 100)]);
    });

    test('no reading at all gives no months', () {
      expect(
        readingPerMonth(
          [_card(DateTime(2026, 1, 9), chapter: (5, 0))],
          first: DateTime(2026),
          last: DateTime(2026, 12),
        ),
        isEmpty,
      );
    });
  });
}
