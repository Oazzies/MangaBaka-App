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

  /// The account is out of reach once the import wrote to it.
  Future<String> unread(ImportPlan plan) async {
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) account.readError = NetworkException(message: 'gone');
    };
    final outcome = await importer.run(plan);
    account
      ..onRead = null
      ..readError = null;
    expect(outcome.isVerified, isFalse);
    return outcome.backupId;
  }

  /// Every try of the next batch fails.
  void loseNextBatch() => account.batchErrors.addAll([
    for (var i = 0; i < 3; i++) NetworkException(message: 'timed out'),
  ]);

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
    loseNextBatch();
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

  group('an undo after an import that could not be read back', () {
    String day(DateTime at) => at.toIso8601String().split('T').first;

    test('keeps what changed since in any field', () async {
      final id = await unread(await plan());
      account.entries[1]!['note'] = 'written later';
      account.entries[9]!['progress_chapter'] = 30;

      final undone = await importer.undo(id);

      expect((undone.removed, undone.restored, undone.kept), (0, 0, 2));
      expect(account.entries[1]!['note'], 'written later');
      expect(account.entries[1]!['progress_chapter'], 55);
      expect(account.entries[9]!['progress_chapter'], 30);
    });

    test('keeps what was put on a list, hidden or ranked since', () async {
      for (final (field, value) in [
        ('list_ids', [3]),
        ('is_private', true),
        ('priority', 30),
      ]) {
        final id = await unread(await plan());
        account.entries[9]![field] = value;
        final undone = await importer.undo(id);
        expect((undone.removed, undone.kept), (0, 1), reason: field);
        account.entries.remove(9);
      }
    });

    test('keeps what was saved long after it, also unchanged', () async {
      final id = await unread(await plan());
      final later = DateTime.now().toUtc().add(const Duration(days: 1));
      for (final entry in account.entries.values) {
        entry['updated_at'] = later.toIso8601String();
      }
      final undone = await importer.undo(id);
      expect((undone.removed, undone.restored, undone.kept), (0, 0, 2));
    });

    test('takes back what nobody touched, also with a date the server '
        'filled in', () async {
      final id = await unread(
        ImportPlan([
          ImportChange(
            seriesId: 1,
            title: 'Series 1',
            values: EntryValues(const {EntryField.state: 'completed'}),
            basis: (await account.reader.read())[1],
          ),
          ...(await plan()).changes.skip(1),
        ]),
      );
      account.entries[1]!['finish_date'] = day(DateTime.now());
      account.entries[9]!['start_date'] = day(DateTime.now().toUtc());

      final undone = await importer.undo(id);

      expect((undone.removed, undone.restored, undone.kept), (1, 1, 0));
      expect(account.entries[1]!['state'], 'reading');
      expect(account.entries[1]!['finish_date'], isNull);
    });

    test('keeps a date the server cannot have filled in', () async {
      final id = await unread(await plan());
      account.entries[1]!['start_date'] = day(DateTime.now());
      account.entries[9]!['start_date'] = '2020-02-02';
      final undone = await importer.undo(id);
      expect((undone.removed, undone.restored, undone.kept), (0, 0, 2));
    });
  });

  group('an undo of an import that failed before the next one worked', () {
    Future<(String, String)> twice() async {
      loseNextBatch();
      final first = await importer.run(await plan());
      final second = await importer.run(await plan());
      expect((first.failed.length, second.failed.length), (2, 0));
      return (first.backupId, second.backupId);
    }

    test('leaves what the next one did', () async {
      final (first, second) = await twice();

      var undone = await importer.undo(first);
      expect((undone.removed, undone.restored, undone.kept), (0, 0, 2));
      expect(account.entries[1]!['progress_chapter'], 55);
      expect(account.entries.keys, [1, 9]);

      undone = await importer.undo(second);
      expect((undone.removed, undone.restored, undone.kept), (1, 1, 0));
    });

    test('leaves what the next one did again after a correction', () async {
      final first = await importer.run(await plan());
      account.entries[1]!['progress_chapter'] = 40;
      account.entries.remove(9);
      await importer.run(await plan());

      final undone = await importer.undo(first.backupId);
      expect((undone.removed, undone.restored, undone.kept), (0, 0, 2));
      expect(account.entries.keys, [1, 9]);
    });

    test('takes back what the next one asked for in vain', () async {
      final first = await unread(await plan());
      final rated = ImportChange(
        seriesId: 1,
        title: 'Series 1',
        values: EntryValues(const {EntryField.rating: 90}),
        basis: (await account.reader.read())[1],
      );
      loseNextBatch();
      final next = await importer.run(ImportPlan([rated]));
      expect(next.failed, hasLength(1));

      final undone = await importer.undo(first);
      expect((undone.removed, undone.restored, undone.kept), (1, 1, 0));
    });

    test(
      'takes back its own late arrivals once the next one is undone',
      () async {
        final (first, second) = await twice();
        await importer.undo(second);
        await account.batch([
          {'series_id': 9, 'state': 'reading'},
        ], insertOnly: true);

        final undone = await importer.undo(first);
        expect((undone.removed, undone.kept), (1, 0));
      },
    );
  });
}
