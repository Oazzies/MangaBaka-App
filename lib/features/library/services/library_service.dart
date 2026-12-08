import 'dart:convert';
import 'dart:async';
import 'package:mangabaka_app/core/database/database.dart' as db;
import 'package:mangabaka_app/features/library/models/library_entry.dart'
    as api;
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_crud_mixin.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';

part 'library_service_remote.dart';

abstract class LibraryServiceBase {
  db.AppDatabase get database;
  ProfileAuthService get auth;
  AuthorizedApi get authorizedApi;
  dynamic get logger;

  ValueNotifier<LibrarySyncStatus> get syncStatus;
  bool get isSyncCancelled;
  void setIsSyncCancelled(bool val);

  Future<void> syncLibrary({String? state, bool deep = false});
  Future<LibraryChangesPage> fetchChanges(String? cursor);
  Future<SeriesLookup> fetchSeriesBatch(
    List<String> ids, {
    bool Function()? isStale,
  });

  void resetInitialSyncTask();
}

class LibraryService extends LibraryServiceBase
    with LibraryCrudMixin, LibrarySyncMixin {
  final _logger = LoggingService.logger;
  late final _seriesClient = LibrarySeriesClient(logger: _logger);
  final ProfileAuthService _auth;
  final db.AppDatabase _db;

  @override
  db.AppDatabase get database => _db;

  @override
  ProfileAuthService get auth => _auth;

  @override
  late final AuthorizedApi authorizedApi = AuthorizedApi(
    auth: () => _auth,
    maxRateLimitRetries: 3,
  );

  @override
  dynamic get logger => _logger;

  @override
  ValueNotifier<LibrarySyncStatus> get syncStatus => _syncStatus;

  @override
  bool get isSyncCancelled => _isSyncCancelled;

  @override
  void setIsSyncCancelled(bool val) => _isSyncCancelled = val;

  @override
  Future<LibraryChangesPage> fetchChanges(String? cursor) =>
      _fetchChanges(cursor);

  @override
  Future<SeriesLookup> fetchSeriesBatch(
    List<String> ids, {
    bool Function()? isStale,
  }) => _seriesClient.fetch(ids, isStale: isStale);

  final ValueNotifier<LibrarySyncStatus> _syncStatus = ValueNotifier(
    LibrarySyncStatus(),
  );

  bool _isSyncCancelled = false;

  void cancelSync() {
    _isSyncCancelled = true;
    resetInitialSyncTask();
    _syncStatus.value = _syncStatus.value.copyWith(
      isSyncing: false,
      clearError: true,
      clearInfo: true,
    );
  }

  LibraryService({required ProfileAuthService auth, db.AppDatabase? database})
    : _auth = auth,
      _db = database ?? getIt<db.AppDatabase>();

  Stream<api.LibraryEntry?> watchEntryFromDb(String seriesId) {
    return _db.libraryEntriesDao
        .watchEntryWithSeries(seriesId)
        .map(
          (dbEntry) => dbEntry != null
              ? DbToApiMapper.libraryEntryFromDb(dbEntry)
              : null,
        )
        .handleError((error, stackTrace) {
          _logger.severe('Error watching entry from db: $error\n$stackTrace');
          return null;
        }, test: (error) => true);
  }

  Stream<List<api.LibraryEntry>> watchEntriesFromDb() {
    return _db.libraryEntriesDao
        .watchAllEntriesWithSeries()
        .map(
          (dbEntries) =>
              dbEntries.map(DbToApiMapper.libraryEntryFromDb).toList(),
        )
        .handleError((error, stackTrace) {
          _logger.severe('Error watching entries from db: $error\n$stackTrace');
          return <api.LibraryEntry>[];
        }, test: (error) => true);
  }

  /// Largest page the feed allows.
  static const int _changesLimit = 1000;

  Future<LibraryChangesPage> _fetchChanges(String? cursor) =>
      _fetchChangesImpl(this, cursor);
}
