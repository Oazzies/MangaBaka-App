part of 'library_sync_mixin.dart';

const String _lastSyncKey = AppConstants.lastSyncKey;
const String _cursorKey = AppConstants.libraryCursorKey;
const String _isIncompleteKey =
    '${AppConstants.prefixStorageKey}library_is_incomplete';

/// Set while an entry is missing because its series could not be fetched;
/// the next sync then scans from the start to get the entry again.
const String _unfetchedKey =
    '${AppConstants.prefixStorageKey}library_series_unfetched';

/// Bump to make the next sync re-fetch every stored series row once.
/// 2: rows built from the lean v2 batch had guessed titles and lacked genres, tags and year.
const String librarySeriesDataKey =
    '${AppConstants.prefixStorageKey}library_series_data_version';
const int librarySeriesDataVersion = 2;

/// Bump to make the next sync read the feed from the start once, without refetching series.
/// 1: lists and entry list ids, which a resumed cursor would never deliver again.
/// 2: entry created_at and updated_at, stored from schema 5.
/// 3: entry priority, stored from schema 7.
const String libraryFeedDataKey =
    '${AppConstants.prefixStorageKey}library_feed_data_version';
const int libraryFeedDataVersion = 3;

/// Forgets where the library sync and the series refresh stand, as on sign-out.
Future<void> clearLibrarySyncPrefs() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_lastSyncKey);
  await prefs.remove(_cursorKey);
  await prefs.remove(_isIncompleteKey);
  await prefs.remove(_unfetchedKey);
  await LibrarySeriesRefresh.reset(prefs);
}

/// True on a fresh install: series rows outlive a sign-out.
Future<bool> _noStoredSeries(AppDatabase database) async {
  final t = database.seriesTable;
  final query = database.selectOnly(t)
    ..addColumns([t.id])
    ..limit(1);
  return await query.getSingleOrNull() == null;
}

/// A bootstrap replays every entry and list, so whatever it did not name is gone.
Future<void> _prune(
  AppDatabase database,
  Set<String>? seen,
  Set<int>? seenLists,
) => database.transaction(() async {
  if (seen != null && seen.isNotEmpty) {
    await database.libraryEntriesDao.deleteEntriesNotIn(seen.toList());
  }
  if (seenLists != null) {
    await database.libraryListsDao.pruneListsNotIn(seenLists);
    await database.libraryListsDao.pruneMembershipsWithoutEntry();
  }
});

extension on LibrarySyncMixin {
  /// Settling the owner may clear the library, which cancels any run in flight,
  /// so it happens before this run claims the sync.
  Future<void> _settleOwner() async {
    try {
      await auth.ensureLibraryOwner();
    } catch (e, st) {
      logger.severe('Library owner check failed', e, st);
      syncStatus.value = syncStatus.value.copyWith(
        isSyncing: false,
        error: ErrorMessages.describe(e),
      );
      rethrow;
    }
  }
}
