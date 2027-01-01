import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

import 'support/fake_account.dart';

void main() {
  late Directory root;
  var owner = 'reader';
  var now = DateTime.utc(2026, 12, 26, 10);
  late BackupStore store;
  final account = FakeAccount(
    entries: {
      1: {'progress_chapter': 4},
      2: {},
    },
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_backups');
    owner = 'reader';
    now = DateTime.utc(2026, 12, 26, 10);
    store = BackupStore(
      root: () async => root,
      owner: () async => owner,
      now: () => now,
    );
  });
  tearDown(() => root.delete(recursive: true));

  Future<BackupInfo> save([
    BackupReason reason = BackupReason.beforeImport,
  ]) async => store.save(await account.reader.read(), reason: reason);

  test('keeps a readable copy', () async {
    final info = await save();
    expect(info.entries, 2);
    expect((await store.read(info.id))[1]!.values.chapter, 4);
    expect((await store.list()).single.id, info.id);
    expect((await store.file(info.id)).existsSync(), isTrue);
  });

  test('two in the same second stay apart', () async {
    final a = await save();
    final b = await save();
    expect(a.id, isNot(b.id));
    expect(await store.list(), hasLength(2));
  });

  test('keeps the newest ten', () async {
    for (var i = 0; i < 12; i++) {
      now = now.add(const Duration(minutes: 1));
      await save();
    }
    final kept = await store.list();
    expect(kept, hasLength(BackupStore.keep));
    expect(kept.first.at.isAtSameMomentAs(now), isTrue);
  });

  test('another account sees none of them', () async {
    await save();
    owner = 'someone else';
    expect(await store.list(), isEmpty);
  });

  test('says so when the disk refuses', () async {
    final blocked = File('${root.path}/file')..writeAsStringSync('');
    store = BackupStore(
      root: () async => Directory(blocked.path),
      owner: () async => owner,
    );
    await expectLater(
      save(),
      throwsA(
        isA<TransferException>().having(
          (e) => e.key,
          'key',
          'import_backup_failed',
        ),
      ),
    );
  });

  test('of several tries to merge a series, the last one counts', () async {
    const write = PlannedWrite(
      seriesId: 3,
      title: '',
      isNew: false,
      values: EntryValues.empty,
    );
    final import = await save();
    final undone = await save(BackupReason.beforeReview);
    await store.saveRecord(
      undone.id,
      const ImportRecord(writes: [write], merged: {1: 3, 2: 3}),
    );
    await store.markUndone(undone.id);
    var since = await store.since(import.id);
    expect(
      [since.merged, since.undone],
      [
        {1: 3, 2: 3},
        {1, 2},
      ],
    );

    final last = await save(BackupReason.beforeReview);
    await store.saveRecord(
      last.id,
      const ImportRecord(writes: [], merged: {1: 3, 2: 4}),
    );
    since = await store.since(import.id);
    expect(
      [since.merged, since.undone],
      [
        {1: 3, 2: 4},
        isEmpty,
      ],
    );
  });

  test('remembers what an import did until it is undone', () async {
    final info = await save();
    expect((await store.list()).single.canUndo, isFalse);

    final entry = (await account.reader.read())[1]!;
    await store.saveRecord(
      info.id,
      ImportRecord(
        writes: [
          PlannedWrite(
            seriesId: 1,
            title: 'One',
            isNew: false,
            values: EntryValues(const {EntryField.chapter: 4}),
            listIds: const {3},
          ).withAfter(entry),
        ],
        createdLists: const [3],
      ),
    );
    expect((await store.list()).single.canUndo, isTrue);

    final record = (await store.record(info.id))!;
    final write = record.writes.single;
    expect(record.createdLists, [3]);
    expect((write.title, write.isNew), ('One', false));
    expect(write.listIds, {3});
    expect(write.values.chapter, 4);
    expect(write.after!.sameContent(entry), isTrue);

    await store.markUndone(info.id);
    expect((await store.list()).single.canUndo, isFalse);
  });
}
