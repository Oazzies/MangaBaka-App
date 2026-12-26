import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/export_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_deps.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_files.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';
import 'package:mangabaka_app/features/transfer/services/series_matcher.dart';
import 'package:mangabaka_app/features/transfer/services/tracker_profiles.dart';

import '../../../support/fake_services.dart';
import '../../lists/lists_fakes.dart';
import 'fake_account.dart';

/// Windows keeps a file that was just written locked for a moment.
Future<void> deleteFolder(Directory folder) async {
  for (var tries = 0; folder.existsSync() && tries < 20; tries++) {
    try {
      folder.deleteSync(recursive: true);
    } on FileSystemException {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}

/// The whole import and export against an account in memory; backups go to a folder of the test.
class FakeTransferDeps extends Fake implements TransferDeps {
  FakeTransferDeps({
    required this.account,
    required this.folder,
    this.series = const [],
    this.titles = const {},
    bool signedIn = true,
  }) : auth = FakeAuth(signedIn: signedIn);

  final FakeAccount account;
  final Directory folder;

  /// What the library on this device knows.
  final List<Series> series;

  /// What a search for a title answers.
  final Map<String, List<Series>> titles;

  @override
  final ProfileAuthService auth;

  @override
  late final SeriesSearchService search = FakeSeriesSearch(series);

  /// Holds back every answer of a title search while it is set.
  Completer<void>? matchGate;

  /// Holds back every batch that is written while it is set.
  Completer<void>? writeGate;
  bool backupsFail = false;
  int refreshes = 0;

  late final BackupStore store = BackupStore(
    root: () async =>
        backupsFail ? throw const FileSystemException('disk full') : folder,
    owner: () async => 'me',
  );

  late final LibraryImporter importer = LibraryImporter(
    reader: account.reader,
    backups: store,
    writer: AccountWriter((sent, {required insertOnly}) async {
      await writeGate?.future;
      await account.batch(sent, insertOnly: insertOnly);
    }, pause: (_) async {}),
    actions: account.actions,
    knownSeries: _known,
  );

  Future<Map<int, Series>> _known() async => {
    for (final s in series) int.parse(s.id): s,
  };

  SeriesLookup _byId(List<String> ids) => SeriesLookup([
    for (final s in series)
      if (ids.contains(s.id)) s,
  ]);

  @override
  ImportController importController() => ImportController(
    readAccount: account.reader.read,
    knownSeries: _known,
    matcher: (known) => SeriesMatcher(
      known: known,
      byId: (ids) async => _byId(ids),
      bySource: (_, _) async => const [],
      byTitle: (title) async {
        await matchGate?.future;
        return titles[title] ?? const [];
      },
    ),
    importer: importer,
    profiles: TrackerProfiles(
      client: MockClient((_) async => http.Response('', 404)),
    ),
    afterWrite: () async => refreshes++,
  );

  @override
  ExportController exportController() => ExportController(
    readAccount: account.reader.read,
    knownSeries: _known,
    fetchSeries: (ids) async => _byId(ids),
  );

  @override
  BackupsController backupsController() => BackupsController(
    store: store,
    importer: importer,
    afterWrite: () async => refreshes++,
  );

  @override
  void dispose() {}
}

class FakeTransferFiles extends Fake implements TransferFiles {
  List<(String, Uint8List)> next = const [];
  final Map<String, Uint8List> saved = {};
  final Map<String, Uint8List> shared = {};
  List<String>? asked;

  void answer(String name, String text) => next = [(name, utf8.encode(text))];

  @override
  Future<List<(String, Uint8List)>> pick(
    List<String> extensions, {
    bool several = false,
  }) async {
    asked = extensions;
    return next;
  }

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    saved[name] = bytes;
    return true;
  }

  @override
  Future<void> share(String name, Uint8List bytes, String mimeType) async =>
      shared[name] = bytes;
}
