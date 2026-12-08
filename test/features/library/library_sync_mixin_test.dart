import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(() async {
    await h.setUp();
    SharedPreferences.setMockInitialValues({
      AppConstants.libraryCursorKey: 'saved',
      librarySeriesDataKey: librarySeriesDataVersion,
      libraryFeedDataKey: libraryFeedDataVersion,
    });
  });
  tearDown(h.tearDown);

  http.Response emptyFeed() => http.Response(
    jsonEncode({
      'data': const [],
      'pagination': {'cursor': 'next', 'more': false},
    }),
    200,
  );

  int feedCalls() =>
      h.requests.where((r) => r.url.path.endsWith('/changes')).length;

  test('a sync asked for during another runs one more pass after it', () async {
    final firstPage = Completer<void>();

    await h.withServer(
      (request) async {
        if (feedCalls() == 1) await firstPage.future;
        return emptyFeed();
      },
      () async {
        final first = h.service.syncLibrary();
        await pumpEventQueue();
        final second = h.service.syncLibrary();
        final third = h.service.syncLibrary();
        firstPage.complete();
        await Future.wait([first, second, third]);
      },
    );

    expect(feedCalls(), 2);
  });

  test('a cancel while a sync runs drops the follow-up pass', () async {
    final firstPage = Completer<void>();

    await h.withServer(
      (request) async {
        if (feedCalls() == 1) await firstPage.future;
        return emptyFeed();
      },
      () async {
        final first = h.service.syncLibrary();
        await pumpEventQueue();
        final second = h.service.syncLibrary();
        h.service.cancelSync();
        firstPage.complete();
        await Future.wait([first, second]);
      },
    );

    expect(feedCalls(), 1);
  });
}
