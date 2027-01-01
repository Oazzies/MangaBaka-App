import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

import '../transfer/support/fake_account.dart';
import 'support/review_fixtures.dart';

void main() {
  late FakeAccount account;
  late FakeCatalog catalog;
  late List<Series> flagged;
  late List<Series> saved;
  late SeriesReviewLoader loader;

  void library(Map<int, Series> gone, {Iterable<Series> others = const []}) {
    flagged = [...gone.values];
    catalog = FakeCatalog([...gone.values, ...others]);
    account = FakeAccount(
      entries: {
        for (final id in gone.keys) id: const {'progress_chapter': 5},
      },
    );
    saved = [];
    loader = SeriesReviewLoader(
      readAccount: () => account.reader.read(),
      flagged: () async => flagged,
      lookUp: catalog.lookUp,
      saveSeries: (series) async => saved.addAll(series),
    );
  }

  test('sorts what is merged, in the library twice and removed', () async {
    library(
      {
        1: catalogSeries(1, state: 'deleted'),
        2: catalogSeries(2, state: 'merged', into: 12),
        3: catalogSeries(3, state: 'merged', into: 13),
      },
      others: [catalogSeries(12), catalogSeries(13)],
    );
    account.entries[13] = {...account.entries[3]!, 'series_id': 13};

    final review = await loader.load();
    expect(
      [for (final i in review.items) (i.series.id, i.kind, i.target?.id)],
      [
        ('3', ReviewKind.combine, '13'),
        ('2', ReviewKind.move, '12'),
        ('1', ReviewKind.removed, null),
      ],
    );
    expect(review.unresolved, 0);
  });

  test('follows a merge to where it ends', () async {
    library(
      {1: catalogSeries(1, state: 'merged', into: 2)},
      others: [
        catalogSeries(2, state: 'merged', into: 3),
        catalogSeries(3),
      ],
    );
    expect((await loader.load()).items.single.target!.id, '3');
  });

  test('a series whose merge ends nowhere counts as removed', () async {
    library(
      {
        1: catalogSeries(1, state: 'merged', into: 2),
        5: catalogSeries(5, state: 'merged'),
      },
      others: [catalogSeries(2, state: 'deleted')],
    );
    final review = await loader.load();
    expect(
      [for (final i in review.items) i.kind],
      [ReviewKind.removed, ReviewKind.removed],
    );
  });

  test('one merged into a series that cannot be read is not removed', () async {
    library({
      1: catalogSeries(1, state: 'merged', into: 2),
      3: catalogSeries(3, state: 'merged'),
    });
    catalog.series.remove('3');
    final review = await loader.load();
    expect(review.items, isEmpty);
    expect(review.unresolved, 2);
  });

  test('merges that go round in a circle are not offered', () async {
    library(
      {1: catalogSeries(1, state: 'merged', into: 2)},
      others: [catalogSeries(2, state: 'merged', into: 1)],
    );
    final review = await loader.load();
    expect(review.items, isEmpty);
    expect(review.unresolved, 1);
  });

  test('one that is active again is stored and not offered', () async {
    library({1: catalogSeries(1, state: 'merged', into: 2)});
    catalog.series['1'] = catalogSeries(1);
    final review = await loader.load();
    expect(review.items, isEmpty);
    expect(review.unresolved, 0);
    expect(saved.single.state, 'active');
  });

  test(
    'one the catalog cannot answer for now is counted, not guessed',
    () async {
      library(
        {
          1: catalogSeries(1, state: 'merged', into: 2),
          4: catalogSeries(4, state: 'deleted'),
        },
        others: [catalogSeries(2)],
      );
      catalog.failing.add('2');
      final review = await loader.load();
      expect(review.items.single.series.id, '4');
      expect(review.unresolved, 1);

      catalog.failing.clear();
      expect((await loader.load()).items.length, 2);
    },
  );

  test(
    'falls back to what is stored when the old series has no page',
    () async {
      library(
        {1: catalogSeries(1, state: 'merged', into: 2)},
        others: [catalogSeries(2)],
      );
      catalog.series.remove('1');
      final item = (await loader.load()).items.single;
      expect(item.kind, ReviewKind.move);
      expect(item.series.title, 'Series 1');
    },
  );

  test('an entry the account no longer has is left out', () async {
    library({1: catalogSeries(1, state: 'deleted')});
    account.entries.clear();
    expect((await loader.load()).items, isEmpty);
  });

  test('one that is gone from the account is not looked up', () async {
    library({1: catalogSeries(1, state: 'deleted')});
    account.entries.clear();
    catalog.failing.add('1');
    expect((await loader.load()).unresolved, 0);
    expect(catalog.asked, isEmpty);
  });

  test('without a connection it fails instead of showing half', () async {
    library({1: catalogSeries(1, state: 'deleted')});
    catalog.isOffline = true;
    await expectLater(loader.load(), throwsA(isA<NetworkException>()));
  });

  test('nothing flagged asks the catalog nothing', () async {
    library({});
    expect((await loader.load()).items, isEmpty);
    expect(catalog.asked, isEmpty);
  });

  test('sorting again keeps the choices and needs no request', () async {
    library(
      {
        1: catalogSeries(1, state: 'merged', into: 9),
        2: catalogSeries(2, state: 'merged', into: 9),
      },
      others: [catalogSeries(9)],
    );
    account.entries[1]!['rating'] = 70;
    account.entries[9] = {...account.entries[1]!, 'series_id': 9, 'rating': 90};
    final first = await loader.load();
    final asked = catalog.asked.length;
    first.items.first.choose(EntryField.rating, ReviewSide.old);

    account.entries.remove(2);
    final again = loader.sort(await account.reader.read(), first.items);
    expect(catalog.asked.length, asked);
    expect(again.single, same(first.items.first));
    expect(again.single.values.rating, 70);

    account.entries[9]!['rating'] = 95;
    final changed = loader.sort(await account.reader.read(), again);
    expect(changed.single, isNot(same(first.items.first)));
    expect(changed.single.isResolved, isFalse);
  });
}
