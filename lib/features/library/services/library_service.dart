import 'dart:convert';
import 'dart:async';
import 'package:mangabaka_app/core/database/database.dart' as db;
import 'package:mangabaka_app/features/library/models/library_entry.dart'
    as api;
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/edits/checked_edits.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_sender.dart';
import 'package:mangabaka_app/features/library/services/edits/unsent_edits.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/library/services/mappers/library_entry_memo.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_crud_mixin.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_local_edits.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';

part 'library_service_remote.dart';

abstract class LibraryServiceBase {
  db.AppDatabase get database;
  ProfileAuthService get auth;
  AuthorizedApi get authorizedApi;
  dynamic get logger;

  late final unsentEdits = UnsentEdits(database);

  late final localEdits = LibraryLocalEdits(
    database: database,
    unsent: unsentEdits,
    readAgain: () {
      if (isSyncCancelled) return;
      unawaited(
        syncLibrary().catchError((Object e) {
          logger.warning('Sync after a refused edit failed: $e');
        }),
      );
    },
  );

  late final editSender = EditSender(
    unsent: unsentEdits,
    localEdits: localEdits,
    api: authorizedApi,
    account: () => auth.libraryOwnerId(),
    confirmAccount: () => auth.ensureLibraryOwner(),
    session: () => auth.session,
    isUnreachable: () => health?.isDown ?? false,
  );

  late final checkedEdits = CheckedEdits(
    database: database,
    sender: editSender,
    unsent: unsentEdits,
    api: authorizedApi,
  );

  BackendHealthService? get health;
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
  final BackendHealthService? health;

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

  late final WaitingEdits waitingEdits = WaitingEdits(
    database: _db,
    sender: editSender,
    auth: _auth,
    health: health,
    sync: () async {
      await syncLibrary();
      await waitingEditsDone;
    },
  );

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

  LibraryService({
    required ProfileAuthService auth,
    db.AppDatabase? database,
    this.health,
  }) : _auth = auth,
       _db = database ?? getIt<db.AppDatabase>();

  /// A view on the shared library watch: no query of its own, and it emits only when this
  /// entry's mapped object changes, which [LibraryEntryMemo] limits to real row changes.
  Stream<api.LibraryEntry?> watchEntryFromDb(String seriesId) => _sharedEntries
      .map((entries) => _entriesById(entries)[seriesId])
      .distinct(identical)
      // The shared watch already logged it.
      .handleError((Object _) {});

  List<api.LibraryEntry>? _indexedEntries;
  Map<String, api.LibraryEntry> _entryIndex = const {};

  Map<String, api.LibraryEntry> _entriesById(List<api.LibraryEntry> entries) {
    if (!identical(entries, _indexedEntries)) {
      _indexedEntries = entries;
      _entryIndex = {for (final entry in entries) entry.series.id: entry};
    }
    return _entryIndex;
  }

  /// Every reader shares one database watch and one mapping; a late subscriber gets the latest
  /// list at once. The watch stops when the last reader leaves.
  Stream<List<api.LibraryEntry>> watchEntriesFromDb() => _sharedEntries;

  late final Stream<List<api.LibraryEntry>> _sharedEntries = Stream.multi((
    listener,
  ) {
    final latest = _latestEntries;
    if (latest != null) listener.add(latest);
    final sub = _entriesHub.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listener.onCancel = sub.cancel;
  });

  List<api.LibraryEntry>? _latestEntries;
  StreamSubscription<List<db.LibraryEntryWithSeries>>? _entriesWatch;
  final LibraryEntryMemo _entryMemo = LibraryEntryMemo();

  late final StreamController<List<api.LibraryEntry>> _entriesHub =
      StreamController.broadcast(
        onListen: () {
          _entriesWatch = _db.libraryEntriesDao
              .watchAllEntriesWithSeries()
              .listen(
                (rows) => _entriesHub.add(
                  _latestEntries = _entryMemo.map(rows),
                ),
                onError: (Object error, StackTrace stackTrace) {
                  _logger.severe(
                    'Error watching entries from db',
                    error,
                    stackTrace,
                  );
                  _entriesHub.addError(error, stackTrace);
                },
              );
        },
        onCancel: () {
          _entriesWatch?.cancel();
          _entriesWatch = null;
          _latestEntries = null;
        },
      );


  /// Largest page the feed allows.
  static const int _changesLimit = 1000;

  Future<LibraryChangesPage> _fetchChanges(String? cursor) =>
      _fetchChangesImpl(this, cursor);
}
