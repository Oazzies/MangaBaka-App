import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

import 'support/review_fixtures.dart';

ReviewItem combine(Map<String, Object?> old, Map<String, Object?> current) =>
    ReviewItem(
      series: catalogSeries(1, state: 'merged', into: 2),
      entry: accountEntry(1, old),
      target: catalogSeries(2),
      current: accountEntry(2, current),
    );

void main() {
  test('what an item needs follows from what is in the library', () {
    final removed = ReviewItem(
      series: catalogSeries(1, state: 'deleted'),
      entry: accountEntry(1, const {}),
    );
    final move = ReviewItem(
      series: catalogSeries(1, state: 'merged', into: 2),
      entry: accountEntry(1, const {}),
      target: catalogSeries(2),
    );
    expect(removed.kind, ReviewKind.removed);
    expect(move.kind, ReviewKind.move);
    expect(combine(const {}, const {}).kind, ReviewKind.combine);
  });

  test('a move takes everything along', () {
    final entry = accountEntry(1, const {
      'state': 'completed',
      'progress_chapter': 40,
      'note': 'mine',
      'is_private': true,
      'priority': 30,
      'list_ids': [4, 5],
    });
    final item = ReviewItem(
      series: catalogSeries(1, state: 'merged', into: 2),
      entry: entry,
      target: catalogSeries(2),
    );
    expect(item.values, entry.values);
    expect(item.listIds, {4, 5});
    expect(item.isResolved, isTrue);
  });

  test('the furthest progress and its status are chosen in advance', () {
    final item = combine(
      const {
        'state': 'reading',
        'progress_chapter': 10,
        'progress_volume': 18,
        'number_of_rereads': 1,
      },
      const {
        'state': 'completed',
        'progress_chapter': 90,
        'progress_volume': 12,
        'number_of_rereads': 3,
      },
    );
    expect(item.isResolved, isTrue);
    expect(item.values.state, 'completed');
    expect(item.values.chapter, 90);
    expect(item.values.volume, 18);
    expect(item.values.rereads, 3);
  });

  test('a started series beats a planned one when neither has progress', () {
    expect(
      combine(
        const {'state': 'reading'},
        const {'state': 'plan_to_read'},
      ).values.state,
      'reading',
    );
    expect(
      combine(
        const {'state': 'plan_to_read'},
        const {'state': 'paused'},
      ).values.state,
      'paused',
    );
  });

  test('it stays private if either one was', () {
    for (final (old, current) in [(true, false), (false, true)]) {
      final item = combine({'is_private': old}, {'is_private': current});
      expect(item.isResolved, isTrue);
      expect(item.values.isPrivate, isTrue);
    }
  });

  test('a gap is filled, and what only the new series has stays', () {
    final item = combine(
      const {'rating': 80, 'start_date': '2024-01-01', 'priority': 30},
      const {'note': 'kept', 'read_link': 'https://example.org/a'},
    );
    expect(item.isResolved, isTrue);
    expect(item.values.rating, 80);
    expect(item.values.startDate, '2024-01-01');
    expect(item.values.priority, 30);
    expect(item.values.note, 'kept');
    expect(item.values.readLink, 'https://example.org/a');
  });

  test('the default priority says nothing', () {
    final item = combine(const {'priority': 20}, const {'priority': 30});
    expect(item.differences, isEmpty);
    expect(item.values.priority, 30);
  });

  test('a finish date follows the status that is kept', () {
    final item = combine(
      const {
        'state': 'completed',
        'progress_chapter': 50,
        'finish_date': '2024-05-05',
      },
      const {'state': 'reading', 'progress_chapter': 60},
    );
    expect(item.values.state, 'reading');
    expect(item.values.finishDate, isNull);

    item.choose(EntryField.finishDate, ReviewSide.old);
    expect(item.values.finishDate, '2024-05-05');
  });

  test('the earliest start date is chosen in advance', () {
    final item = combine(
      const {'start_date': '2023-01-01'},
      const {'start_date': '2024-01-01'},
    );
    expect(item.values.startDate, '2023-01-01');
  });

  test('a rating, a link and a note that differ wait for a choice', () {
    final item = combine(
      const {
        'rating': 70,
        'note': 'old words',
        'read_link': 'https://example.org/old',
      },
      const {
        'rating': 90,
        'note': 'new words',
        'read_link': 'https://example.org/new',
      },
    );
    expect(item.isResolved, isFalse);
    expect(item.open, 3);
    expect(item.values.rating, 90);

    item
      ..choose(EntryField.rating, ReviewSide.old)
      ..choose(EntryField.readLink, ReviewSide.current)
      ..choose(EntryField.note, ReviewSide.both);
    expect(item.isResolved, isTrue);
    expect(item.values.rating, 70);
    expect(item.values.readLink, 'https://example.org/new');
    expect(item.values.note, 'new words\n\nold words');
  });

  test('a whole side can be taken at once', () {
    final item = combine(
      const {'state': 'dropped', 'rating': 70, 'progress_chapter': 3},
      const {'state': 'reading', 'rating': 90, 'progress_chapter': 8},
    )..chooseAll(ReviewSide.old);
    expect(item.values.state, 'dropped');
    expect(item.values.rating, 70);
    expect(item.values.chapter, 3);
  });

  test('lists are added together, up to what the server takes', () {
    final item = combine(
      {
        'list_ids': [for (var i = 20; i < 45; i++) i],
      },
      {
        'list_ids': [for (var i = 0; i < 20; i++) i],
      },
    );
    expect(item.listIds.length, 30);
    expect(item.listIds.take(20), [for (var i = 0; i < 20; i++) i]);
  });

  test('two equal entries have nothing to choose', () {
    final item = combine(
      const {'progress_chapter': 4, 'note': 'same  words'},
      const {'progress_chapter': 4, 'note': 'same words'},
    );
    expect(item.differences, isEmpty);
    expect(item.isResolved, isTrue);
  });
}
