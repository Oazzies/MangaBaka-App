import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

/// How a sync drives LibrarySeriesRefresh.
void main() {
  final h = LibraryCrudTestHarness();

  setUp(() async {
    await h.setUp();
    await h.seedEntry('42', totalChapters: '10');
    SharedPreferences.setMockInitialValues({
      AppConstants.libraryCursorKey: 'saved',
      AppConstants.lastSyncKey: '2026-12-01T00:00:00Z',
      librarySeriesDataKey: librarySeriesDataVersion,
      libraryFeedDataKey: libraryFeedDataVersion,
    });
  });
  tearDown(h.tearDown);

  Future<String?> totalChapters(String id) async => (await (h.db.select(
    h.db.seriesTable,
  )..where((t) => t.id.equals(id))).getSingle()).totalChapters;

  final emptyFeed = http.Response(
    jsonEncode({
      'data': [],
      'pagination': {'limit': 1000, 'cursor': 'next', 'more': false},
    }),
    200,
  );
  final freshBatch = http.Response(
    jsonEncode({
      'data': [
        {'id': 42, 'title': 'Series 42', 'total_chapters': 12},
      ],
    }),
    200,
  );

  bool isFeed(http.Request r) => r.url.path.endsWith('/changes');

  test('a sync with no changes still refreshes stored series', () async {
    await h.withServer(
      (r) async => isFeed(r) ? emptyFeed : freshBatch,
      () async {
        await h.service.syncLibrary();
        await h.service.seriesRefreshDone;
      },
    );

    expect(await totalChapters('42'), '12');
  });

  test('a failed refresh does not fail the sync', () async {
    await h.withServer(
      (r) async =>
          isFeed(r) ? emptyFeed : throw http.ClientException('offline'),
      () async {
        await h.service.syncLibrary();
        await h.service.seriesRefreshDone;
      },
    );

    expect(await totalChapters('42'), '10');
    expect(h.service.syncStatus.value.error, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConstants.libraryCursorKey), 'next');
  });

  group('on a first import', () {
    setUp(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.lastSyncKey);
      await prefs.remove(AppConstants.libraryCursorKey);
    });

    Future<void> import(String feedSeriesId) => h.withServer(
      (r) async => isFeed(r)
          ? http.Response(
              jsonEncode({
                'data': [
                  {
                    'type': 'entry',
                    'action': 'upsert',
                    'revision': 1,
                    'current': {
                      'id': 7,
                      'series_id': int.parse(feedSeriesId),
                      'state': 'reading',
                    },
                  },
                ],
                'pagination': {'limit': 1000, 'cursor': 'c', 'more': false},
              }),
              200,
            )
          : freshBatch,
      () async {
        await h.service.syncLibrary();
        await h.service.seriesRefreshDone;
      },
    );

    test('series rows kept from before still get refreshed', () async {
      // A sign-out removes entries but keeps their series rows.
      await h.db.delete(h.db.libraryEntriesTable).go();

      await import('42');

      expect(await totalChapters('42'), '12');
    });

    test('into an empty table it fetches each series once', () async {
      await h.db.delete(h.db.libraryEntriesTable).go();
      await h.db.delete(h.db.seriesTable).go();

      await import('42');

      expect(h.requests.where((r) => !isFeed(r)), hasLength(1));
    });
  });

  test('the sync is done before the refresh is', () async {
    final batch = Completer<http.Response>();

    await h.withServer(
      (r) => isFeed(r) ? Future.value(emptyFeed) : batch.future,
      () async {
        await h.service.syncLibrary();
        expect(h.service.syncStatus.value.isSyncing, isFalse);
        expect(await totalChapters('42'), '10');

        batch.complete(freshBatch);
        await h.service.seriesRefreshDone;
      },
    );

    expect(await totalChapters('42'), '12');
  });

  test('a sync during a refresh runs, and the older refresh stops', () async {
    final first = Completer<http.Response>();
    final firstSent = Completer<void>();
    var batches = 0;

    await h.withServer(
      (r) {
        if (isFeed(r)) return Future.value(emptyFeed);
        if (++batches > 1) return Future.value(freshBatch);
        firstSent.complete();
        return first.future;
      },
      () async {
        await h.service.syncLibrary();
        final older = h.service.seriesRefreshDone;
        await firstSent.future;
        await h.service.syncLibrary();
        await h.service.seriesRefreshDone;

        first.complete(
          http.Response(
            jsonEncode({
              'data': [
                {'id': 42, 'title': 'Series 42', 'total_chapters': 99},
              ],
            }),
            200,
          ),
        );
        await older;
      },
    );

    expect(h.requests.where(isFeed), hasLength(2));
    expect(await totalChapters('42'), '12');
  });
}
