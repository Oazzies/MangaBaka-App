import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

import 'support/fake_account.dart';

void main() {
  late Directory root;
  late FakeAccount account;
  late BackupsController controller;
  late String backupId;
  var refreshed = 0;

  setUp(() async {
    refreshed = 0;
    root = await Directory.systemTemp.createTemp('mb_backups');
    account = FakeAccount(
      entries: {
        1: {'progress_chapter': 40},
      },
    );
    var minute = 0;
    final store = BackupStore(
      root: () async => root,
      owner: () async => 'me',
      now: () => DateTime.utc(2026, 12, 26, 12, minute++),
    );
    final importer = LibraryImporter(
      reader: account.reader,
      backups: store,
      writer: AccountWriter(account.batch, pause: (_) async {}),
      actions: account.actions,
    );
    controller = BackupsController(
      store: store,
      importer: importer,
      afterWrite: () async => refreshed++,
    );
    final outcome = await importer.run(
      ImportPlan([
        ImportChange(
          seriesId: 1,
          title: 'One',
          values: EntryValues({EntryField.chapter: 90}),
          basis: (await account.reader.read())[1],
        ),
      ]),
    );
    backupId = outcome.backupId;
  });
  tearDown(() {
    controller.dispose();
    return root.delete(recursive: true);
  });

  test('undoes an import and offers it only once', () async {
    await controller.load();
    expect(controller.items.single.canUndo, isTrue);

    final outcome = await controller.undo(backupId);
    expect(outcome!.restored, 1);
    expect(account.entries[1]!['progress_chapter'], 40);
    expect(refreshed, 1);
    expect(controller.items.where((b) => b.canUndo), isEmpty);
    expect(controller.items.length, 2, reason: 'the undo is backed up too');
  });

  test('keeps the undo when it fails', () async {
    account.readError = NetworkException(message: 'offline');
    expect(await controller.undo(backupId), isNull);
    expect(controller.errorKey, 'error_network');
    expect(controller.isUndoing, isFalse);
    expect(controller.items.single.canUndo, isTrue);
    expect(account.entries[1]!['progress_chapter'], 90);
  });

  test('hands out the file of a backup', () async {
    await controller.load();
    final (name, bytes) = await controller.read(controller.items.single);
    expect(name, 'mangabaka-backup-2026-12-26.json');
    expect(jsonDecode(utf8.decode(bytes)), isA<Map<String, dynamic>>());
  });
}
