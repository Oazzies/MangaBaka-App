import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../profile/auth_test_helpers.dart';
import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  test('settling another account\'s library clears it before the sync runs, '
      'and the sync still completes from the start', () async {
    SharedPreferences.setMockInitialValues({
      AppConstants.libraryCursorKey: 'previous-account',
      librarySeriesDataKey: librarySeriesDataVersion,
      libraryFeedDataKey: libraryFeedDataVersion,
      LibraryOwner.ownerKey: 'someone-else',
      LibraryOwner.unverifiedKey: true,
    });
    late LibraryService service;
    final auth = ProfileAuthService(
      storage: h.storage,
      network: FakeAuthNetwork(),
      refresher: (_) async => tokens('new', refresh: 'refresh-2'),
      clearLibrary: () => service.clearLibrary(),
    );
    service = LibraryService(auth: auth, database: h.db);
    await h.seedEntry('7');

    final feeds = <Uri>[];
    await h.withServer((request) async {
      if (request.url.path.endsWith('/changes')) feeds.add(request.url);
      return http.Response(
        jsonEncode({
          'data': const [],
          'pagination': {'cursor': 'fresh', 'more': false},
        }),
        200,
      );
    }, service.syncLibrary);

    expect(await h.db.libraryEntriesDao.getEntryBySeriesId('7'), isNull);
    expect(feeds, hasLength(1));
    expect(feeds.single.queryParameters['cursor'], isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LibraryOwner.ownerKey), 'user-1');
    expect(prefs.getString(AppConstants.libraryCursorKey), 'fresh');
    expect(service.syncStatus.value.isSyncing, isFalse);
  });
}
