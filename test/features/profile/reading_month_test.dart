import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';

import '../../support/activity_fixtures.dart';

ActivitySeriesCard _card(
  DateTime at, {
  (num?, num?)? chapter,
  (num?, num?)? volume,
  String? state,
}) {
  Map<String, dynamic>? change((num?, num?)? c) =>
      c == null ? null : {'from': c.$1, 'to': c.$2};
  return ActivityCard.tryParse(
        ActivityFixtures.seriesCard(
          1,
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

  group('readingIn', () {
    test('counts what was added, chapters and volumes apart', () {
      expect(readingIn(_card(day, chapter: (10, 14), volume: (null, 2))), (
        chapters: 4,
        volumes: 2,
      ));
    });

    test('a correction takes reading back', () {
      expect(readingIn(_card(day, chapter: (120, 112))).chapters, -8);
    });

    test('clearing progress takes nothing back', () {
      expect(readingIn(_card(day, chapter: (200, 0))).chapters, 0);
      expect(readingIn(_card(day, chapter: (200, null))).chapters, 0);
    });

    test('starting a reread counts only what was read again', () {
      final restarted = _card(day, chapter: (200, 5), state: 'rereading');
      expect(readingIn(restarted).chapters, 5);
      final goingOn = _card(day, chapter: (10, 20), state: 'rereading');
      expect(readingIn(goingOn).chapters, 10);
    });

    test('a card without progress reads as nothing', () {
      expect(readingIn(_card(day)), (chapters: 0, volumes: 0));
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

    test('a month of corrections stops at zero', () {
      final months = readingPerMonth(
        [
          _card(DateTime(2026, 1, 9), chapter: (0, 100)),
          _card(DateTime(2026, 2, 9), chapter: (100, 60)),
        ],
        first: DateTime(2026),
        last: DateTime(2026, 2),
      );
      expect(chapters(months), [(1, 100), (2, 0)]);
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
