import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

import 'support/fake_account.dart';

class _FullDisk extends BackupStore {
  _FullDisk(Directory folder)
    : super(root: () async => folder, owner: () async => 'me');

  /// Which save of a record fails, counted from 1.
  int? failsAt;
  int _saves = 0;

  @override
  Future<void> saveRecord(String id, ImportRecord record) {
    if (++_saves == failsAt) {
      throw const TransferException('import_backup_failed');
    }
    return super.saveRecord(id, record);
  }
}

void main() {
  late Directory root;
  late FakeAccount account;
  late _FullDisk backups;
  late LibraryImporter importer;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_import_failures');
    account = FakeAccount(
      entries: {
        1: {'progress_chapter': 40},
      },
      lists: {3: 'Cozy'},
    );
    backups = _FullDisk(root);
    importer = LibraryImporter(
      reader: account.reader,
      backups: backups,
      writer: AccountWriter(account.batch, pause: (_) async {}),
      actions: account.actions,
    );
  });
  tearDown(() => root.delete(recursive: true));

  Future<ImportPlan> plan({List<String> lists = const []}) async {
    final now = await account.reader.read();
    return ImportPlan([
      ImportChange(
        seriesId: 1,
        title: 'Series 1',
        values: EntryValues(const {EntryField.chapter: 55}),
        lists: lists,
        basis: now[1],
      ),
      ImportChange(
        seriesId: 9,
        title: 'Series 9',
        values: EntryValues(const {EntryField.state: 'reading'}),
        lists: lists,
      ),
    ]);
  }

  test('an import that is on the account never reads as one that did not '
      'start', () async {
    backups.failsAt = 2;
    final outcome = await importer.run(await plan());
    expect((outcome.added.length, outcome.changed.length), (1, 1));

    final undone = await importer.undo(outcome.backupId);
    expect((undone.removed, undone.restored, undone.failed), (1, 1, 0));
    expect(account.entries.keys, [1]);
    expect(account.entries[1]!['progress_chapter'], 40);
  });

  test('new lists go again when nothing may be written after all', () async {
    backups.failsAt = 1;
    await expectLater(
      importer.run(await plan(lists: ['New'])),
      throwsA(isA<TransferException>()),
    );
    expect(account.writes, 0);
    expect(account.lists, {3: 'Cozy'});
  });

  test('what arrives after the check can still be undone', () async {
    account.batchErrors.addAll([
      for (var i = 0; i < 3; i++) NetworkException(message: 'timed out'),
    ]);
    final outcome = await importer.run(await plan());
    expect(outcome.failed, hasLength(2));

    await account.batch([
      {'series_id': 9, 'state': 'reading'},
    ], insertOnly: true);
    final undone = await importer.undo(outcome.backupId);

    expect((undone.removed, undone.restored, undone.kept), (1, 0, 0));
    expect(account.entries.keys, [1]);
  });

  test('a refused series leaves nothing to undo', () async {
    account.refused.addAll([1, 9]);
    final outcome = await importer.run(await plan());
    expect(outcome.failed, hasLength(2));
    expect((await backups.list()).single.canUndo, isFalse);
  });

  test('an undo counts what the server stored differently', () async {
    final altering = LibraryImporter(
      reader: account.reader,
      backups: backups,
      writer: AccountWriter((sent, {required insertOnly}) async {
        await account.batch(sent, insertOnly: insertOnly);
        account.entries[1]!['progress_chapter'] = 54;
      }, pause: (_) async {}),
      actions: account.actions,
    );
    final outcome = await altering.run(await plan());
    expect(outcome.failed.single.seriesId, 1);

    final undone = await altering.undo(outcome.backupId);
    expect((undone.removed, undone.restored, undone.kept), (1, 0, 1));
    expect(account.entries[1]!['progress_chapter'], 54);
  });
}
