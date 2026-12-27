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

void main() {
  late Directory root;
  late FakeAccount account;
  late BackupStore backups;
  late LibraryImporter importer;

  LibraryImporter build(Directory folder) {
    backups = BackupStore(root: () async => folder, owner: () async => 'me');
    return LibraryImporter(
      reader: account.reader,
      backups: backups,
      writer: AccountWriter(account.batch, pause: (_) async {}),
      actions: account.actions,
    );
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_import');
    account = FakeAccount(
      entries: {
        1: {
          'progress_chapter': 40,
          'rating': 90,
          'note': 'mine',
          'list_ids': [3],
        },
        2: {'state': 'completed', 'finish_date': '2025-05-05'},
        3: {'progress_chapter': 7},
      },
      lists: {3: 'Cozy'},
    );
    importer = build(root);
  });
  tearDown(() => root.delete(recursive: true));

  Future<ImportChange> change(
    int id,
    Map<EntryField, Object?> values, {
    List<String> lists = const [],
  }) async => ImportChange(
    seriesId: id,
    title: 'Series $id',
    values: EntryValues(values),
    lists: lists,
    basis: (await account.reader.read())[id],
  );

  test('writes only what was agreed to', () async {
    final before = {...account.entries[1]!};
    final outcome = await importer.run(
      ImportPlan([
        await change(1, {EntryField.chapter: 55}),
        await change(9, {EntryField.state: 'reading', EntryField.chapter: 3}),
      ]),
    );

    expect((outcome.added.length, outcome.changed.length), (1, 1));
    expect(outcome.failed, isEmpty);
    expect(outcome.isVerified, isTrue);
    expect(account.entries[1], {
      ...before,
      'progress_chapter': 55,
      'updated_at': account.entries[1]!['updated_at'],
    });
    expect(account.entries[9]!['progress_chapter'], 3);
    expect(account.writes, 2);
  });

  test('writes nothing without a backup', () async {
    final blocked = File('${root.path}/file')..writeAsStringSync('');
    importer = build(Directory(blocked.path));
    await expectLater(
      importer.run(
        ImportPlan([
          await change(1, {EntryField.chapter: 55}),
        ]),
      ),
      throwsA(isA<TransferException>()),
    );
    expect(account.writes, 0);
  });

  test('writes nothing when the library cannot be read', () async {
    final plan = ImportPlan([
      await change(1, {EntryField.chapter: 55}),
    ]);
    account.readError = NetworkException(message: 'gone');
    await expectLater(importer.run(plan), throwsA(isA<NetworkException>()));
    expect(account.writes, 0);
  });

  test('leaves alone what changed after the review', () async {
    final plan = ImportPlan([
      await change(1, {EntryField.chapter: 55}),
      await change(3, {EntryField.chapter: 8}),
      await change(9, {EntryField.state: 'reading'}),
    ]);
    account.entries[1]!['progress_chapter'] = 60;
    await account.batch([
      {'series_id': 9, 'state': 'dropped'},
    ], insertOnly: true);

    final outcome = await importer.run(plan);

    expect([for (final c in outcome.movedOn) c.seriesId], [1, 9]);
    expect(account.entries[1]!['progress_chapter'], 60);
    expect(account.entries[9]!['state'], 'dropped');
    expect(account.entries[3]!['progress_chapter'], 8);
  });

  test('adds to lists, makes missing ones, and keeps the others', () async {
    await importer.run(
      ImportPlan([
        await change(1, const {}, lists: ['cozy', 'New']),
        await change(3, const {}, lists: ['new']),
      ]),
    );
    expect(account.lists, {3: 'Cozy', 100: 'New'});
    expect(account.entries[1]!['list_ids'], [3, 100]);
    expect(account.entries[3]!['list_ids'], [100]);
  });

  test('a list from a file is made private, as it may have been', () async {
    await importer.run(
      ImportPlan(
        [
          await change(1, const {}, lists: ['From the file', 'Shown']),
        ],
        publicLists: {'shown'},
      ),
    );
    expect(account.lists.values, ['Cozy', 'From the file', 'Shown']);
    expect(account.privateLists, {'From the file'});
  });

  test('replaces lists only when asked to', () async {
    await importer.run(
      ImportPlan([
        await change(1, const {}, lists: ['New']),
      ], replaceLists: true),
    );
    expect(account.entries[1]!['list_ids'], [100]);
  });

  test(
    'replacing lists leaves a series without a new one on its own',
    () async {
      final before = account.entries[1]!['list_ids'];
      await importer.run(
        ImportPlan([
          await change(1, {EntryField.chapter: 99}),
        ], replaceLists: true),
      );
      expect(account.entries[1]!['progress_chapter'], 99);
      expect(account.entries[1]!['list_ids'], before);
      expect(before, isNotEmpty);
    },
  );

  test('a failed list leaves nothing behind', () async {
    final plan = ImportPlan([
      await change(1, const {}, lists: ['New']),
    ]);
    account.listError = ApiException(message: 'full', statusCode: 400);
    await expectLater(importer.run(plan), throwsA(isA<ApiException>()));
    expect(account.writes, 0);
    expect(account.lists, {3: 'Cozy'});
  });

  test('names the ones the server refused', () async {
    account.refused.add(9);
    final outcome = await importer.run(
      ImportPlan([
        await change(8, {EntryField.state: 'reading'}),
        await change(9, {EntryField.state: 'reading'}),
      ]),
    );
    expect(outcome.added.single.seriesId, 8);
    expect(outcome.failed.single.seriesId, 9);
  });

  test('says when the result could not be read back', () async {
    final plan = ImportPlan([
      await change(9, {EntryField.state: 'reading'}),
    ]);
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) account.readError = NetworkException(message: 'gone');
    };
    final outcome = await importer.run(plan);
    expect(outcome.isVerified, isFalse);
    expect(outcome.added, hasLength(1));
    expect((await backups.list()).single.canUndo, isTrue);
  });

  group('undo', () {
    Future<ImportOutcome> import() async => importer.run(
      ImportPlan([
        await change(
          1,
          {EntryField.chapter: 55, EntryField.startDate: '2024-01-01'},
          lists: ['New'],
        ),
        await change(2, {EntryField.state: 'dropped'}),
        await change(8, {EntryField.state: 'reading'}),
        await change(9, {EntryField.state: 'reading'}),
      ]),
    );

    test('puts everything back as it was', () async {
      final before = await account.reader.read();
      final outcome = await import();
      final undone = await importer.undo(outcome.backupId);

      expect((undone.removed, undone.restored), (2, 2));
      expect((undone.kept, undone.failed), (0, 0));
      final after = await account.reader.read();
      expect(after.entries.keys, before.entries.keys);
      for (final entry in before.entries.values) {
        expect(after[entry.seriesId]!.sameContent(entry), isTrue);
      }
      expect(after.lists, before.lists);
      expect((await backups.list()).any((b) => b.canUndo), isFalse);
    });

    test('keeps what changed since the import', () async {
      final outcome = await import();
      account.entries[1]!['progress_chapter'] = 56;
      account.entries[9]!['rating'] = 70;

      final undone = await importer.undo(outcome.backupId);

      expect((undone.removed, undone.restored, undone.kept), (1, 1, 2));
      expect(account.entries[1]!['progress_chapter'], 56);
      expect(account.entries[9]!['rating'], 70);
      expect(account.lists, {3: 'Cozy', 100: 'New'});
    });

    test('saves a backup of its own first', () async {
      final outcome = await import();
      await importer.undo(outcome.backupId);
      final reasons = [for (final b in await backups.list()) b.reason];
      expect(reasons, [BackupReason.beforeUndo, BackupReason.beforeImport]);
    });

    test('works after an import that was cut short', () async {
      final before = await account.reader.read();
      final plan = ImportPlan([
        await change(1, {EntryField.chapter: 55}),
        await change(8, {EntryField.state: 'reading'}),
      ]);
      account.onRead = () {
        if (account.writes > 0) throw StateError('the app was closed');
      };
      account.batchErrors.clear();
      final outcome = await importer.run(plan);
      account.onRead = null;
      account.entries[1] = {...account.entries[1]!, 'progress_chapter': 40};

      final undone = await importer.undo(outcome.backupId);

      expect((undone.removed, undone.kept), (1, 0));
      final after = await account.reader.read();
      expect(after[1]!.sameContent(before[1]), isTrue);
      expect(after[8], isNull);
    });
  });
}
