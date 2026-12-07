import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/library/services/library_series_refresh.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  Future<String?> totalChapters(String id) async => (await (h.db.select(
    h.db.seriesTable,
  )..where((t) => t.id.equals(id))).getSingle()).totalChapters;

  group('LibrarySeriesRefresh', () {
    late List<List<String>> fetched;
    late DateTime clock;

    LibrarySeriesRefresh refresh({int sliceSize = 250}) => LibrarySeriesRefresh(
      database: h.db,
      sliceSize: sliceSize,
      now: () => clock,
      fetchSeries: (ids) async {
        fetched.add(ids);
        return [
          for (final id in ids)
            Series.fromJson({
              'id': id,
              'title': 'New $id',
              'total_chapters': 12,
            }),
        ];
      },
    );

    setUp(() {
      fetched = [];
      clock = DateTime.utc(2026, 12, 7, 12);
    });

    test('rewrites stored series with what the catalog says now', () async {
      await h.seedEntry('1', totalChapters: '10');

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
          await h.seedEntry(id);
        }
        final r = refresh(sliceSize: 2);

        for (var i = 0; i < 3; i++) {
          await r.run();
          clock = clock.add(LibrarySeriesRefresh.interval);
        }

        expect(fetched, [
          ['1', '2'],
          ['3', '1'],
          ['2', '3'],
        ]);
      },
    );

    test('waits out the interval between runs', () async {
      await h.seedEntry('1');
      final r = refresh();

      await r.run();
      clock = clock.add(
        LibrarySeriesRefresh.interval - const Duration(minutes: 1),
      );
      await r.run();

      expect(fetched, hasLength(1));
    });

    test('after a full download it only starts the interval', () async {
      await h.seedEntry('1');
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
      await h.seedEntry('1', totalChapters: '10');

      await refresh().run(isStale: () => true);

      expect(await totalChapters('1'), '10');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LibrarySeriesRefresh.afterKey), isNull);
      expect(prefs.getString(LibrarySeriesRefresh.ranAtKey), isNull);
    });
  });

  group('library sync', () {
    test('a sync with no changes still refreshes stored series', () async {
      await h.seedEntry('42', totalChapters: '10');
      SharedPreferences.setMockInitialValues({
        AppConstants.libraryCursorKey: 'saved',
        AppConstants.lastSyncKey: '2026-12-01T00:00:00Z',
        librarySeriesDataKey: librarySeriesDataVersion,
        libraryFeedDataKey: libraryFeedDataVersion,
      });

      await h.withServer((r) async {
        if (r.url.path.endsWith('/changes')) {
          return http.Response(
            jsonEncode({
              'data': [],
              'pagination': {'limit': 1000, 'cursor': 'next', 'more': false},
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 42, 'title': 'Series 42', 'total_chapters': 12},
            ],
          }),
          200,
        );
      }, () => h.service.syncLibrary());

      expect(await totalChapters('42'), '12');
      expect(h.service.syncStatus.value.isSyncing, isFalse);
    });

    test('a failed refresh does not fail the sync', () async {
      await h.seedEntry('42', totalChapters: '10');
      SharedPreferences.setMockInitialValues({
        AppConstants.libraryCursorKey: 'saved',
        AppConstants.lastSyncKey: '2026-12-01T00:00:00Z',
        librarySeriesDataKey: librarySeriesDataVersion,
        libraryFeedDataKey: libraryFeedDataVersion,
      });

      await h.withServer((r) async {
        if (r.url.path.endsWith('/changes')) {
          return http.Response(
            jsonEncode({
              'data': [],
              'pagination': {'limit': 1000, 'cursor': 'next', 'more': false},
            }),
            200,
          );
        }
        throw http.ClientException('offline');
      }, () => h.service.syncLibrary());

      expect(await totalChapters('42'), '10');
      expect(h.service.syncStatus.value.error, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.libraryCursorKey), 'next');
    });
  });
}
