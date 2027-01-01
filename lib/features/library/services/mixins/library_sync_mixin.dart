import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_series_refresh.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_changes.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_runs.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';

part 'library_sync_state_part.dart';

mixin LibrarySyncMixin on LibraryServiceBase {
  bool _hasPerformedInitialSync = false;
  Future<void>? _initialSyncTask;

  /// The cancel flag alone is not enough: the next sync resets it and revives a cancelled loop,
  /// which then double-writes rows or writes the old account's entries after logout.
  int _syncGeneration = 0;

  late final LibrarySeriesRefresh _seriesRefresh = LibrarySeriesRefresh(
    database: database,
    fetchSeries: (ids, isStale) => fetchSeriesBatch(ids, isStale: isStale),
  );

  Future<void> _seriesRefreshRun = Future.value();

  /// Completes when the series refresh the last sync started has finished.
  @visibleForTesting
  Future<void> get seriesRefreshDone => _seriesRefreshRun;

  Future<void> _waitingRun = Future.value();

  /// Completes when the edits that waited for the last sync are sent, or still wait.
  Future<void> get waitingEditsDone => _waitingRun;

  bool _isStale(int generation) =>
      isSyncCancelled || generation != _syncGeneration;

  Future<bool> isLibraryIncomplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isIncompleteKey) ?? false;
  }

  Future<void> performInitialSyncIfNeeded() async {
    if (_hasPerformedInitialSync) return;
    if (_initialSyncTask != null) return _initialSyncTask;

    _initialSyncTask = _doInitialSync();
    return _initialSyncTask;
  }

  Future<void> _doInitialSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSync = prefs.getString(_lastSyncKey);

      if (lastSync != null || prefs.getString(_cursorKey) != null) {
        logger.info(
          'Library already imported. Performing incremental catch-up.',
        );
        _hasPerformedInitialSync = true;
        unawaited(
          syncLibrary().catchError((Object e) {
            logger.warning('Background catch-up sync failed: $e');
          }),
        );
        return;
      }

      logger.info('No previous sync found. Performing full initial import...');
      await importFullLibrary();
      if (!isSyncCancelled) {
        _hasPerformedInitialSync = true;
      }
    } on NetworkException catch (e) {
      logger.warning('Initial import failed: $e');
      _initialSyncTask = null;
      rethrow;
    } catch (e, st) {
      logger.severe('Failed to perform initial import', e, st);
      _initialSyncTask = null;
      rethrow;
    }
  }

  Future<void> importFullLibrary() async {
    if (_runs.active != null || syncStatus.value.isSyncing) return;
    await _runs.track(() => _runSync(deep: true));
  }

  late final LibrarySyncRuns _runs = LibrarySyncRuns(logger);

  /// The change feed has no state filter, so [state] is ignored.
  @override
  Future<void> syncLibrary({String? state, bool deep = false}) async {
    final running = _runs.active;
    if (running != null) {
      if (!deep) {
        logger.info('Sync already in progress; another pass follows it.');
        final generation = _syncGeneration;
        return _runs.followUp(
          stillWanted: () => !_isStale(generation),
          pass: syncLibrary,
        );
      }
      logger.info('Sync already in progress, deep refresh waits for it.');
      try {
        await running;
      } catch (e) {
        logger.fine('Preceding sync failed before deep refresh: $e');
      }
      if (_runs.active != null) return;
    }
    await _runs.track(() => _runSync(deep: deep));
  }

  Future<void> _runSync({required bool deep}) async {
    if (syncStatus.value.isSyncing) {
      logger.info(
        'Sync already in progress, skipping incremental sync request.',
      );
      return;
    }

    await _settleOwner();
    setIsSyncCancelled(false);
    final generation = ++_syncGeneration;
    syncStatus.value = LibrarySyncStatus(isSyncing: true);

    try {
      await auth.getValidAccessToken();
      final prefs = await SharedPreferences.getInstance();
      // Re-fetching old-generation series rows needs a scan from the start of the feed.
      final refreshSeries =
          (prefs.getInt(librarySeriesDataKey) ?? 0) < librarySeriesDataVersion;
      final rescanFeed =
          (prefs.getInt(libraryFeedDataKey) ?? 0) < libraryFeedDataVersion;
      final retryMissing = prefs.getBool(_unfetchedKey) ?? false;
      var cursor = (deep || refreshSeries || rescanFeed || retryMissing)
          ? null
          : prefs.getString(_cursorKey);
      // Series rows outlive a sign-out, so only a scan into an empty table fetches every one.
      final fetchesAll =
          refreshSeries || (cursor == null && await _noStoredSeries(database));
      final failed = <String>{};
      var restarted = false;
      var totalFetched = 0;
      // Only a scan from the start can prune; a resumed one has not seen the earlier pages.
      Set<String>? seen = cursor == null ? <String>{} : null;
      Set<int>? seenLists = cursor == null ? <int>{} : null;
      logger.info(
        'Starting library sync (${cursor == null ? 'full scan' : 'from cursor'})',
      );
      if (seen != null) await prefs.setBool(_isIncompleteKey, true);
      localEdits.startRun();

      while (true) {
        if (_isStale(generation)) return;
        localEdits.askForPage();
        final page = await fetchChanges(cursor);
        if (_isStale(generation)) return;

        if (page.rejected) {
          if (cursor != null && !restarted) {
            logger.warning('Library cursor rejected; scanning from the start.');
            restarted = true;
            cursor = null;
            seen = <String>{};
            seenLists = <int>{};
            await prefs.remove(_cursorKey);
            await prefs.setBool(_isIncompleteKey, true);
            continue;
          }
          logger.warning('Library change feed rejected the request.');
          await prefs.setBool(_isIncompleteKey, true);
          syncStatus.value = syncStatus.value.copyWith(isSyncing: false);
          return;
        }

        final applied = await _applyChanges(
          page.items,
          seen,
          seenLists,
          generation,
          failed,
          refreshSeries: refreshSeries,
        );
        if (applied == null || _isStale(generation)) return;
        totalFetched += applied;
        syncStatus.value = syncStatus.value.copyWith(
          // The feed may repeat an entry, so a full scan counts distinct ids.
          currentEntries: seen?.length ?? totalFetched,
          error: null,
        );

        // Saved only once the page is durably applied.
        final previous = cursor;
        if (page.cursor != null) {
          cursor = page.cursor;
          if (!localEdits.overruledPage) {
            await prefs.setString(_cursorKey, page.cursor!);
          }
        }
        if (!page.more) break;
        // A feed that says "more" but gives nothing new would loop forever.
        if (page.cursor == null || (page.cursor == previous && applied == 0)) {
          logger.warning('Library feed made no progress; stopping the scan.');
          break;
        }
        // Let the UI breathe between pages of a very large library.
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      if (_isStale(generation)) return;
      await _prune(database, seen, seenLists);
      if (seenLists != null) {
        await prefs.setInt(libraryFeedDataKey, libraryFeedDataVersion);
      }
      await prefs.setBool(_isIncompleteKey, false);
      // With a stored row only a series' data is stale; without one its entry
      // is missing, and only a scan from the start sends that entry again.
      final stale = await database.seriesDao.existingIds(failed);
      final missing = failed.difference(stale);
      // An entry still missing may come back, and its edits are waiting for it.
      if (missing.isEmpty) await database.unsentEditsDao.removeWithoutEntry();
      if (failed.isNotEmpty) {
        logger.warning('${failed.length} series could not be fetched.');
      }
      await LibrarySeriesRefresh.retryFirst(prefs, stale);
      // A resumed scan never sees the earlier misses, so it can't clear the flag.
      if (seen != null || missing.isNotEmpty) {
        await prefs.setBool(_unfetchedKey, missing.isNotEmpty);
      }
      await prefs.setInt(librarySeriesDataKey, librarySeriesDataVersion);
      await prefs.setString(
        _lastSyncKey,
        DateTime.now().toUtc().toIso8601String(),
      );
      logger.info('Library sync completed. Applied $totalFetched entries.');
      syncStatus.value = syncStatus.value.copyWith(isSyncing: false);
      // Not awaited: it must not hold the sync indicator or turn away the next sync.
      _seriesRefreshRun = _seriesRefresh.run(
        justFetchedAll: fetchesAll,
        isStale: () => _isStale(generation),
      );
      // An overruled page is compared with the edits only when the next sync reads it again.
      if (!localEdits.overruledPage) _waitingRun = editSender.sendWaiting();
    } catch (e, st) {
      logger.severe('Library sync failed', e, st);
      if (generation == _syncGeneration) {
        syncStatus.value = syncStatus.value.copyWith(
          isSyncing: false,
          error: ErrorMessages.describe(e),
        );
      }
      rethrow;
    }
  }

  Future<int?> _applyChanges(
    List<Map<String, dynamic>> items,
    Set<String>? seen,
    Set<int>? seenLists,
    int generation,
    Set<String> failed, {
    bool refreshSeries = false,
  }) => applyLibraryFeedChanges(
    items: items,
    seen: seen,
    seenLists: seenLists,
    refreshSeries: refreshSeries,
    database: database,
    localEdits: localEdits,
    logger: logger,
    fetchSeriesBatch: (ids) async {
      final lookup = await fetchSeriesBatch(
        ids,
        isStale: () => _isStale(generation),
      );
      // The feed can repeat a series; a later success clears an earlier miss.
      failed
        ..removeAll(lookup.series.map((s) => s.id))
        ..addAll(lookup.failed);
      return lookup.series;
    },
    isStale: () => _isStale(generation),
  );

  /// The invalidated loop exits without touching [syncStatus], so callers clear isSyncing.
  @override
  void resetInitialSyncTask() {
    _hasPerformedInitialSync = false;
    _initialSyncTask = null;
    _syncGeneration++;
  }
}
