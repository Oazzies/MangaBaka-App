import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

import 'support/fake_account.dart';

void main() {
  late Directory root;
  late FakeAccount account;
  late BackupStore store;
  late LibraryImporter importer;
  late String oldest;

  List<Object?> chapters() => [
    for (final entry in account.entries.values) entry['progress_chapter'],
  ];

  /// An import took both series further, and nine more backups were made since.
  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_oldest_backup');
    account = FakeAccount(
      entries: {
        1: {'progress_chapter': 40},
        2: {'progress_chapter': 7},
      },
    );
    var minute = 0;
    store = BackupStore(
      root: () async => root,
      owner: () async => 'me',
      now: () => DateTime.utc(2026, 12, 26, 12, minute++),
    );
    importer = LibraryImporter(
      reader: account.reader,
      backups: store,
      writer: AccountWriter(account.batch, pause: (_) async {}),
      actions: account.actions,
    );
    final before = await account.reader.read();
    final outcome = await importer.run(
      ImportPlan([
        for (final id in [1, 2])
          ImportChange(
            seriesId: id,
            title: 'Series $id',
            values: EntryValues(const {EntryField.chapter: 90}),
            basis: before[id],
          ),
      ]),
    );
    oldest = outcome.backupId;
    for (var i = 1; i < BackupStore.keep; i++) {
      await store.save(
        await account.reader.read(),
        reason: BackupReason.beforeImport,
      );
    }
    expect((await store.list()).last.id, oldest);
  });
  tearDown(() => root.delete(recursive: true));

  test('an undo that succeeds says so, and ten backups are left', () async {
    final undone = await importer.undo(oldest);

    expect((undone.restored, undone.failed), (2, 0));
    expect(chapters(), [40, 7]);
    final left = await store.list();
    expect(left, hasLength(BackupStore.keep));
    expect(left.first.reason, BackupReason.beforeUndo);
    expect(left.map((b) => b.id), isNot(contains(oldest)));
  });

  test('an undo that partly fails keeps the backup for another try', () async {
    account.refused.add(2);
    final first = await importer.undo(oldest);

    expect((first.restored, first.failed), (1, 1));
    expect(chapters(), [40, 90]);
    final kept = await store.list();
    expect(kept, hasLength(BackupStore.keep + 1));
    expect((kept.last.id, kept.last.canUndo), (oldest, true));
    expect((await store.read(oldest))[2]!.values.chapter, 7);

    account.refused.clear();
    expect((await importer.undo(oldest)).failed, 0);
    expect(chapters(), [40, 7]);
    expect(await store.list(), hasLength(BackupStore.keep));
  });

  test('the next import brings it back to ten', () async {
    account.refused.add(2);
    await importer.undo(oldest);
    await store.save(
      await account.reader.read(),
      reason: BackupReason.beforeImport,
    );
    expect(await store.list(), hasLength(BackupStore.keep));
  });
}
