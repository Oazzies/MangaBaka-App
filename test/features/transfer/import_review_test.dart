import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';

import 'support/sample_review.dart';

void main() {
  const state = EntryField.state;
  const chapter = EntryField.chapter;
  const rating = EntryField.rating;

  test('sorts every row into what the import would do with it', () {
    final r = review(
      [
        for (var i = 1; i <= 4; i++) entry(i, v: {state: 'reading'}),
        entry(1),
        for (var i = 6; i <= 9; i++) entry(i),
      ],
      library: account({
        2: {state: 'reading'},
        3: {state: 'paused'},
        4: {chapter: 3},
      }),
      match: false,
    );
    expect(r.count(RowKind.pending), 9);
    expect(r.matched, 0);

    for (var i = 0; i < 5; i++) {
      r.setMatch(i, SeriesMatch.found(series(r.rows[i].entry.seriesId!)));
    }
    r
      ..setMatch(5, const SeriesMatch.notFound())
      ..setMatch(6, const SeriesMatch.failed())
      ..setMatch(7, SeriesMatch.choose([series(8), series(80)]));

    expect(
      [for (final row in r.rows) r.kindOf(row)],
      [
        RowKind.added,
        RowKind.same,
        RowKind.conflict,
        RowKind.fills,
        RowKind.repeated,
        RowKind.notFound,
        RowKind.failed,
        RowKind.choose,
        RowKind.pending,
      ],
    );
    expect(r.matched, 8);
    expect(
      r.kindOf(r.inReviewOrder.first),
      RowKind.conflict,
      reason: 'what needs the user comes first',
    );
  });

  test('a new series without a status gets the chosen one', () {
    final r = review([
      entry(1, v: {chapter: 4}),
      entry(2, v: {state: 'dropped'}),
    ]);
    expect(r.withoutState, 1);
    r.addAs = 'considering';

    final [first, second] = r.plan.changes;
    expect(first.values, values({chapter: 4, state: 'considering'}));
    expect(second.values, values({state: 'dropped'}));
    expect(r.plan.added, 2);
  });

  test('the statuses of the file can be left out', () {
    final r = review(
      [
        entry(1, v: {state: 'dropped', chapter: 4}),
        entry(2, v: {state: 'dropped', chapter: 60}),
        entry(3, v: {state: 'dropped'}),
      ],
      library: account({
        2: {state: 'reading', chapter: 45},
        3: {state: 'reading'},
      }),
    );
    expect(r.hasFileStates, isTrue);
    r.chooseSide(r.rows[1], Side.imported);

    r.useFileStates = false;
    expect(r.withoutState, 1);
    expect(r.kindOf(r.rows[2]), RowKind.same);
    final [first, second] = r.plan.changes;
    expect(first.values, values({chapter: 4, state: 'plan_to_read'}));
    expect(second.values, values({chapter: 60}));

    r.useFileStates = true;
    expect(r.withoutState, 0);
    expect(
      r.rows[1].isResolved,
      isFalse,
      reason: 'the status is a conflict again',
    );
  });

  test('a gap is filled and keeps what the library has', () {
    final r = review(
      [
        entry(1, v: {chapter: 4, rating: 80}),
      ],
      library: account({
        1: {state: 'reading', chapter: 4},
      }),
    );
    expect(r.kindOf(r.rows.single), RowKind.fills);
    expect(r.plan.changes.single.values, values({rating: 80}));
    expect(r.plan.changes.single.basis, r.account[1]);
    expect((r.plan.added, r.plan.changed), (0, 1));
  });

  group('a conflict', () {
    late ImportReview r;
    late ImportRow row;

    setUp(() {
      r = review(
        [
          entry(1, v: {state: 'completed', chapter: 60, rating: 90}),
        ],
        library: account({
          1: {state: 'reading', chapter: 45},
        }),
      );
      row = r.rows.single;
    });

    test('changes nothing at all until each field has a choice', () {
      expect(r.kindOf(row), RowKind.conflict);
      expect(r.unresolved, 1);
      expect(r.plan.changes, isEmpty);

      r.choose(row, state, Side.library);
      expect(r.unresolved, 1);
      expect(r.plan.changes, isEmpty, reason: 'the chapter is still open');

      r.choose(row, chapter, Side.imported);
      expect(r.unresolved, 0);
      expect(r.kindOf(row), RowKind.conflict, reason: 'it stays where it is');
      expect(r.plan.changes.single.values, values({chapter: 60, rating: 90}));
    });

    test('kept as it is writes nothing, not even the gaps', () {
      r.chooseSide(row, Side.library);
      expect(r.unresolved, 0);
      expect(row.side, Side.library);
      expect(r.plan.changes, isEmpty);
    });

    test('takes everything from the import', () {
      r.chooseSideForAll(Side.imported);
      expect(
        r.plan.changes.single.values,
        values({state: 'completed', chapter: 60, rating: 90}),
      );
    });

    test('is forgotten when the row becomes another series', () {
      r.chooseSide(row, Side.imported);
      r.pick(row, series(2));
      expect(r.kindOf(row), RowKind.added);
      r.pick(row, series(1));
      expect(r.unresolved, 1);
    });
  });

  test('furthest read decides progress and leaves a rating open', () {
    final r = review(
      [
        entry(1, v: {state: 'reading', chapter: 60, rating: 50}),
        entry(2, v: {state: 'paused', chapter: 5}),
        entry(3, v: {state: 'paused', chapter: 9}),
      ],
      library: account({
        1: {state: 'paused', chapter: 45, rating: 90},
        2: {state: 'reading', chapter: 45},
        3: {state: 'reading', chapter: 9},
      }),
    );
    r.chooseFurthestRead();

    final [ahead, behind, level] = r.rows;
    expect(ahead.choices, {state: Side.imported, chapter: Side.imported});
    expect(ahead.isResolved, isFalse);
    expect(behind.choices, {state: Side.library, chapter: Side.library});
    expect(level.choices, isEmpty);
    expect(r.unresolved, 2);
  });

  test('completed counts as further than a status without chapters', () {
    EntryValues of(String s, [int? c]) => values({state: s, chapter: c});
    Side? furthest(EntryValues a, EntryValues b) => ImportReview.furthest(a, b);
    expect(furthest(of('completed'), of('reading', 50)), Side.library);
    expect(furthest(of('plan_to_read'), of('reading', 1)), Side.imported);
    expect(furthest(of('reading', 9), of('completed', 9)), Side.imported);
    expect(furthest(of('reading'), of('paused')), isNull);
  });

  test('a skipped row makes room for the next one of the same series', () {
    final r = review([
      entry(1, v: {chapter: 4}),
      entry(1, v: {chapter: 9}),
    ]);
    expect(r.count(RowKind.repeated), 1);
    r.setSkipped(r.rows.first, true);
    expect(r.plan.changes.single.values.chapter, 9);
  });

  group('lists', () {
    test('go on every series, named as the account has them', () {
      final r = review(
        [
          entry(1, lists: ['Winter ']),
          entry(2, v: {chapter: 3}),
          entry(3, v: {chapter: 3}),
        ],
        library: account(
          {
            2: {chapter: 3},
            3: {chapter: 3},
          },
          on: {
            3: {7},
          },
        ),
      )..lists = ['favourites'];

      expect(r.count(RowKind.fills), 1, reason: 'it joins a list');
      expect(r.count(RowKind.same), 1, reason: 'it is on that list');
      expect(r.plan.changes.first.lists, ['favourites', 'Winter']);

      r.useFileLists = false;
      expect(r.plan.changes.first.lists, ['favourites']);
    });

    test('replacing is a change, and never leaves a series without one', () {
      final r = review(
        [
          entry(1, v: {chapter: 3}, lists: ['Favourites']),
          entry(2, v: {chapter: 3}),
        ],
        library: account(
          {
            1: {chapter: 3},
            2: {chapter: 3},
          },
          on: {
            1: {7, 8},
            2: {8},
          },
        ),
      );
      expect(r.plan.changes, isEmpty);
      r.replaceLists = true;
      expect([for (final c in r.plan.changes) c.seriesId], [1]);
      expect(r.plan.replaceLists, isTrue);
    });
  });
}
