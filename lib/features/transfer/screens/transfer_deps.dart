import 'package:mangabaka_app/core/database/app_data_location.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_api.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/export_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/services/account_reader.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';
import 'package:mangabaka_app/features/transfer/services/library_write_api.dart';
import 'package:mangabaka_app/features/transfer/services/series_finder.dart';
import 'package:mangabaka_app/features/transfer/services/series_matcher.dart';
import 'package:mangabaka_app/features/transfer/services/tracker_profiles.dart';

/// Puts the import and export together from the app's services.
class TransferDeps {
  TransferDeps({
    required this.auth,
    required this.search,
    required LibraryService library,
    required LibraryListsService lists,
  }) : _library = library,
       _lists = lists;

  factory TransferDeps.fromLocator() => TransferDeps(
    auth: getIt<ProfileAuthService>(),
    search: getIt<SeriesSearchService>(),
    library: getIt<LibraryService>(),
    lists: getIt<LibraryListsService>(),
  );

  final ProfileAuthService auth;
  final SeriesSearchService search;
  final LibraryService _library;
  final LibraryListsService _lists;

  final SeriesFinder _finder = SeriesFinder();
  late final AccountReader reader = AccountReader(_library.fetchChanges);
  late final LibraryBulkApi _bulk = LibraryBulkApi(auth: () => auth);

  late final BackupStore backups = BackupStore(
    root: () => AppDataLocation.directoryFor(AppDataLocation.databaseFiles),
    owner: () async => (await auth.fetchProfile()).id,
  );

  late final AccountWriter writer = AccountWriter(
    LibraryWriteApi(_library.authorizedApi).send,
  );

  late final LibraryImporter _importer = LibraryImporter(
    reader: reader,
    backups: backups,
    writer: writer,
    actions: AccountActions(
      createList: (name, {required isPrivate}) async =>
          (await _lists.create(name, isPrivate: isPrivate)).id,
      deleteList: _lists.delete,
      deleteEntries: _delete,
    ),
    knownSeries: knownSeries,
  );

  ImportController importController() => ImportController(
    readAccount: reader.read,
    knownSeries: knownSeries,
    matcher: (known) => SeriesMatcher(
      known: known,
      byId: _library.fetchSeriesBatch,
      bySource: _finder.bySource,
      byTitle: _finder.byTitle,
    ),
    importer: _importer,
    profiles: TrackerProfiles(),
    afterWrite: _library.syncLibrary,
    addAs: SettingsManager().addLibraryDefaultTab,
  );

  ExportController exportController() => ExportController(
    readAccount: reader.read,
    knownSeries: knownSeries,
    fetchSeries: _library.fetchSeriesBatch,
  );

  BackupsController backupsController() => BackupsController(
    store: backups,
    importer: _importer,
    afterWrite: _library.syncLibrary,
  );

  Future<Map<int, Series>> knownSeries() async => {
    for (final entry in await _library.watchEntriesFromDb().first)
      ?int.tryParse(entry.series.id): entry.series,
  };

  Future<void> _delete(List<int> ids) async {
    for (var i = 0; i < ids.length; i += LibraryBulkApi.maxIds) {
      await _bulk.sendIds(
        ids.skip(i).take(LibraryBulkApi.maxIds).toList(),
        const BulkDelete(),
      );
    }
  }

  void dispose() => _finder.dispose();
}
