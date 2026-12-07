import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/library/services/library_series_refresh.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();
  late List<List<String>> fetched;
  late Map<String, String> statuses;
  late Set<String> failing;
  late List<bool> staleSeen;
  late DateTime clock;

  setUp(() async {
    await h.setUp();
    fetched = [];
    statuses = {};
    failing = {};
    staleSeen = [];
    clock = DateTime.utc(2026, 12, 7, 12);
  });
  tearDown(h.tearDown);

  Future<String?> totalChapters(String id) async => (await (h.db.select(
    h.db.seriesTable,
  )..where((t) => t.id.equals(id))).getSingle()).totalChapters;

  Future<void> seed(String id, {String? status, String? chapters}) async {
    if (status != null) statuses[id] = status;
    await h.seedEntry(id, seriesStatus: status, totalChapters: chapters);
  }

  LibrarySeriesRefresh refresh({int sliceSize = 250}) => LibrarySeriesRefresh(
    database: h.db,
    sliceSize: sliceSize,
    now: () => clock,
    fetchSeries: (ids, isStale) async {
      fetched.add(ids);
      staleSeen.add(isStale());
      return SeriesLookup([
        for (final id in ids)
          if (!failing.contains(id))
            Series.fromJson({
              'id': id,
              'title': 'New $id',
              'total_chapters': 12,
              'status': statuses[id],
            }),
      ], failed: failing.intersection(ids.toSet()));
    },
  );

  Future<void> runTimes(LibrarySeriesRefresh r, int times) async {
    for (var i = 0; i < times; i++) {
      await r.run();
      clock = clock.add(LibrarySeriesRefresh.interval);
    }
  }

  test('rewrites stored series with what the catalog says now', () async {
    await seed('1', chapters: '10');

    await refresh().run();

    expect(fetched, [
      ['1'],
    ]);
    expect(await totalChapters('1'), '12');
  });

  test(
    'takes one slice a run, carrying on after the last and wrapping',
    () async {
      for (final id in ['1', '2', '3']) {
        await seed(id);
      }

      await runTimes(refresh(sliceSize: 2), 3);

      expect(fetched, [
        ['1', '2'],
        ['3', '1'],
        ['2', '3'],
      ]);
    },
  );

  group('by status', () {
    test(
      'ongoing series fill most of a slice, finished ones a fifth',
      () async {
        for (var i = 1; i <= 6; i++) {
          await seed('o$i', status: i.isEven ? 'releasing' : 'hiatus');
        }
        await seed('f1', status: 'completed');
        await seed('f2', status: 'cancelled');

        await runTimes(refresh(sliceSize: 5), 2);

        expect(fetched, [
          ['o1', 'o2', 'o3', 'o4', 'f1'],
          ['o5', 'o6', 'o1', 'o2', 'f2'],
        ]);
      },
    );

    test('series without a known end count as ongoing', () async {
      await seed('a', status: 'unknown');
      await seed('b', status: 'upcoming');
      await seed('c');
      await seed('f', status: 'completed');

      await refresh(sliceSize: 5).run();

      expect(fetched.single, ['a', 'b', 'c', 'f']);
    });

    test('a share one side cannot use goes to the other', () async {
      await seed('o1', status: 'releasing');
      for (var i = 1; i <= 6; i++) {
        await seed('f$i', status: 'completed');
      }

      await refresh(sliceSize: 5).run();

      expect(fetched.single, ['o1', 'f1', 'f2', 'f3', 'f4']);
    });
  });

  test('leaves out merged and deleted series, whose data is final', () async {
    for (final id in ['1', '2', '3']) {
      await seed(id);
    }
    await (h.db.update(h.db.seriesTable)..where((t) => t.id.isIn(['1', '2'])))
        .write(const SeriesTableCompanion(state: Value('merged')));
    await (h.db.update(h.db.seriesTable)..where((t) => t.id.equals('3'))).write(
      const SeriesTableCompanion(state: Value('active')),
    );

    await refresh().run();

    expect(fetched, [
      ['3'],
    ]);
  });

  group('queued for a retry', () {
    test('those series go first', () async {
      for (final id in ['1', '2', '3']) {
        await seed(id);
      }
      final prefs = await SharedPreferences.getInstance();
      await LibrarySeriesRefresh.retryFirst(prefs, ['3']);

      await refresh(sliceSize: 2).run();

      expect(fetched.single, ['3', '1']);
    });

    test('a series that fails again stays queued', () async {
      await seed('1');
      await seed('2');
      final prefs = await SharedPreferences.getInstance();
      await LibrarySeriesRefresh.retryFirst(prefs, ['1', '2']);
      failing = {'2'};

      await refresh().run();

      expect(prefs.getStringList(LibrarySeriesRefresh.retryKey), ['2']);
    });
  });

  test('hands its staleness check to the fetch', () async {
    await seed('1');
    var stale = false;
    final r = LibrarySeriesRefresh(
      database: h.db,
      now: () => clock,
      fetchSeries: (ids, isStale) async {
        stale = true;
        staleSeen.add(isStale());
        return const SeriesLookup([]);
      },
    );

    await r.run(isStale: () => stale);

    expect(staleSeen, [true]);
  });

  test('a last run in the future does not hold it back', () async {
    await seed('1');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      LibrarySeriesRefresh.ranAtKey,
      clock.add(const Duration(days: 365)).toIso8601String(),
    );

    await refresh().run();

    expect(fetched, hasLength(1));
  });

  test('waits out the interval between runs', () async {
    await seed('1');
    final r = refresh();

    await r.run();
    clock = clock.add(
      LibrarySeriesRefresh.interval - const Duration(minutes: 1),
    );
    await r.run();

    expect(fetched, hasLength(1));
  });

  test('after a full download it only starts the interval', () async {
    await seed('1');
    final r = refresh();

    await r.run(justFetchedAll: true);
    expect(fetched, isEmpty);
    clock = clock.add(const Duration(hours: 1));
    await r.run();
    expect(fetched, isEmpty);
    clock = clock.add(LibrarySeriesRefresh.interval);
    await r.run();
    expect(fetched, hasLength(1));
  });

  test('a run that turns stale writes nothing and keeps its place', () async {
    await seed('1', chapters: '10');

    await refresh().run(isStale: () => true);

    expect(await totalChapters('1'), '10');
    final prefs = await SharedPreferences.getInstance();
    for (final key in LibrarySeriesRefresh.keys) {
      expect(prefs.get(key), isNull, reason: key);
    }
  });

  test('a run that is stale from the start fetches nothing', () async {
    await seed('1');

    await refresh().run(isStale: () => true);

    expect(fetched, isEmpty);
  });

  test('a full download that went stale leaves no trace', () async {
    await refresh().run(justFetchedAll: true, isStale: () => true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(LibrarySeriesRefresh.ranAtKey), isNull);
  });

  test('reset forgets its place and the last run', () async {
    await seed('1');
    final r = refresh();
    await r.run();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(LibrarySeriesRefresh.ranAtKey), isNotNull);

    await LibrarySeriesRefresh.reset(prefs);

    for (final key in LibrarySeriesRefresh.keys) {
      expect(prefs.get(key), isNull, reason: key);
    }
  });
}
