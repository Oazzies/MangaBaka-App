import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

import 'support/fake_account.dart';

void main() {
  late Directory root;
  late FakeAccount account;
  late BackupStore backups;
  late LibraryImporter importer;
  late String import;

  /// An import that only put a series on a second list.
  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_undo_lists');
    account = FakeAccount(
      entries: {
        1: {
          'progress_chapter': 40,
          'list_ids': <int>[3],
        },
      },
      lists: {3: 'Cozy', 4: 'Later'},
    );
    backups = BackupStore(root: () async => root, owner: () async => 'me');
    importer = LibraryImporter(
      reader: account.reader,
      backups: backups,
      writer: AccountWriter(account.batch, pause: (_) async {}),
      actions: account.actions,
    );
    final now = await account.reader.read();
    final outcome = await importer.run(
      ImportPlan([
        ImportChange(
          seriesId: 1,
          title: 'Series 1',
          values: EntryValues.empty,
          lists: const ['Later'],
          basis: now[1],
        ),
      ]),
    );
    import = outcome.backupId;
    expect(account.entries[1]!['list_ids'], unorderedEquals([3, 4]));
  });
  tearDown(() => root.delete(recursive: true));

  Future<bool> canUndo() async =>
      (await backups.list()).singleWhere((b) => b.id == import).canUndo;

  test('a refused undo says so and can be tried again', () async {
    account.refused.add(1);
    final refused = await importer.undo(import);
    expect((refused.restored, refused.failed), (0, 1));
    expect(await canUndo(), isTrue);

    account.refused.clear();
    final undone = await importer.undo(import);
    expect((undone.restored, undone.failed), (1, 0));
    expect(account.entries[1]!['list_ids'], [3]);
    expect(await canUndo(), isFalse);
  });

  test('a list that is gone by now does not count as failed', () async {
    account.entries[1]!['list_ids'] = <int>[3, 4];
    account.lists.remove(3);
    final undone = await importer.undo(import);
    expect((undone.restored, undone.failed), (1, 0));
    expect(account.entries[1]!['list_ids'], isEmpty);
  });
}
