import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

import '../transfer/support/fake_account.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/review_fixtures.dart';

void main() {
  late Directory folder;
  late FakeAccount account;
  late BackupStore backups;
  late SeriesReviewWriter writer;
  late List<String> log;
  Object? deleteError;
  void Function()? duringBackup;

  SeriesReviewWriter build({Directory? at}) {
    backups = BackupStore(
      root: () async =>
          at ?? (throw const FileSystemException('the disk is full')),
      owner: () async => 'me',
    );
    return SeriesReviewWriter(
      readAccount: () {
        log.add('read');
        return account.reader.read();
      },
      backups: ReviewBackups(backups, () async {
        duringBackup?.call();
        return const {};
      }),
      writer: AccountWriter((sent, {required insertOnly}) async {
        log.add('write ${[for (final e in sent) e['series_id']].join(',')}');
        await account.batch(sent, insertOnly: insertOnly);
      }, pause: (_) async {}),
      deleteEntry: (id) async {
        log.add('delete $id');
        if (deleteError case final error?) throw error;
        account.entries.remove(int.parse(id));
      },
    );
  }

  setUp(() async {
    log = [];
    deleteError = duringBackup = null;
    folder = await Directory.systemTemp.createTemp('mb_review');
    account = FakeAccount(
      entries: {
        1: {
          'state': 'completed',
          'progress_chapter': 40,
          'rating': 90,
          'note': 'mine',
          'is_private': true,
          'finish_date': '2024-05-05',
          'list_ids': [3],
        },
        2: {'progress_chapter': 7},
        3: {'progress_chapter': 12, 'note': 'other'},
        4: {'state': 'dropped'},
      },
      lists: {3: 'Cozy', 4: 'Gone'},
    );
    writer = build(at: folder);
  });
  tearDown(() => deleteFolder(folder));

  test(
    'a move writes the new entry, checks it, then removes the old',
    () async {
      final old = {...account.entries[1]!};
      final outcome = await writer.settle([
        await reviewItem(account, 1, into: 9),
      ]);

      expect(outcome.done, 1);
      expect(outcome.failed, 0);
      expect(account.entries.containsKey(1), isFalse);
      expect(account.entries[9], {
        ...old,
        'series_id': 9,
        'updated_at': account.entries[9]!['updated_at'],
      });
      expect(log, ['read', 'write 9', 'read', 'delete 1']);
      expect(outcome.account!.entries.keys, isNot(contains(1)));
      expect(outcome.account![9]!.values.chapter, 40);
    },
  );

  test('the backup holds both entries before anything is written', () async {
    await writer.settle([await reviewItem(account, 2, into: 3)]);
    final backup = (await backups.list()).single;
    final saved = await backups.read(backup.id);
    expect(backup.reason, BackupReason.beforeReview);
    expect(saved[2]!.values.chapter, 7);
    expect(saved[3]!.values.note, 'other');
  });

  test('without a backup nothing is touched', () async {
    writer = build();
    final item = await reviewItem(account, 1, into: 9);
    await expectLater(writer.settle([item]), throwsA(isA<TransferException>()));
    expect(log, ['read']);
    expect(account.entries.keys, [1, 2, 3, 4]);
  });

  test('a refused new entry keeps the old one', () async {
    account.refused.add(9);
    final outcome = await writer.settle([
      await reviewItem(account, 1, into: 9),
      await reviewItem(account, 2, into: 10),
    ]);
    expect((outcome.done, outcome.failed), (1, 1));
    expect(account.entries.containsKey(1), isTrue);
    expect(account.entries.containsKey(2), isFalse);
    expect(account.entries[10]!['progress_chapter'], 7);
  });

  test('nothing is removed when the result cannot be read back', () async {
    final item = await reviewItem(account, 1, into: 9);
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) {
        account.readError = NetworkException(message: 'offline');
      }
    };
    final outcome = await writer.settle([item]);
    expect((outcome.done, outcome.failed), (0, 1));
    expect(outcome.error, isA<NetworkException>());
    expect(outcome.account, isNull);
    expect(log, isNot(contains('delete 1')));
    expect(account.entries.containsKey(1), isTrue);
  });

  test('a new entry stored differently keeps the old one', () async {
    final item = await reviewItem(account, 1, into: 9);
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) account.entries[9]!['note'] = null;
    };
    final outcome = await writer.settle([item]);
    expect((outcome.done, outcome.failed), (0, 1));
    expect(account.entries.containsKey(1), isTrue);
  });

  test('an entry that changed since the review is left alone', () async {
    final moved = await reviewItem(account, 1, into: 9);
    final combined = await reviewItem(account, 2, into: 3);
    account.entries[1]!['progress_chapter'] = 41;
    account.entries[3]!['progress_chapter'] = 13;
    final outcome = await writer.settle([moved, combined]);
    expect((outcome.done, outcome.movedOn), (0, 2));
    expect(log, ['read']);
    expect(await backups.list(), isEmpty);
  });

  test('a new series added just before the write stays as it is', () async {
    final item = await reviewItem(account, 1, into: 9);
    duringBackup = () =>
        account.entries[9] = {...account.entries[3]!, 'series_id': 9};
    expect((await writer.settle([item])).failed, 1);
    expect(account.entries[9]!['note'], 'other');
    expect(account.entries, contains(1));
  });

  test('a new series added in the meantime is not overwritten', () async {
    final item = await reviewItem(account, 1, into: 9);
    account.entries[9] = {...account.entries[4]!, 'series_id': 9};
    final outcome = await writer.settle([item]);
    expect(outcome.movedOn, 1);
    expect(account.entries[9]!['state'], 'dropped');
    expect(account.entries.containsKey(1), isTrue);
  });

  test(
    'two series merged into the same one never land on each other',
    () async {
      final outcome = await writer.settle([
        await reviewItem(account, 1, into: 9),
        await reviewItem(account, 2, into: 9),
      ]);
      expect((outcome.done, outcome.movedOn), (1, 1));
      expect(account.entries[9]!['progress_chapter'], 40);
      expect(account.entries.containsKey(2), isTrue);
    },
  );

  test('combining sends only what changes', () async {
    final item = await reviewItem(account, 2, into: 3);
    expect(item.isResolved, isTrue);
    await writer.settle([item]);
    // Chapter 12 and the note were there already.
    expect(log, ['read', 'delete 2']);
    expect(account.entries[3]!['progress_chapter'], 12);
  });

  test('combining writes what was chosen and adds the lists', () async {
    final item = await reviewItem(account, 1, into: 3);
    item.choose(EntryField.note, ReviewSide.both);
    final outcome = await writer.settle([item]);
    expect(outcome.done, 1);
    final now = account.entries[3]!;
    expect(now['progress_chapter'], 40);
    expect(now['state'], 'completed');
    expect(now['finish_date'], '2024-05-05');
    expect(now['note'], 'other\n\nmine');
    expect(now['is_private'], true);
    expect(now['list_ids'], [3]);
  });

  test('an item with an open choice is never written', () async {
    final item = await reviewItem(account, 1, into: 3);
    expect(item.isResolved, isFalse);
    await expectLater(writer.settle([item]), throwsArgumentError);
    expect(log, isEmpty);
  });

  test('removing only removes', () async {
    final outcome = await writer.settle([await reviewItem(account, 4)]);
    expect(outcome.done, 1);
    expect(log, ['read', 'delete 4']);
    expect(account.entries.keys, [1, 2, 3]);
    expect(
      (await backups.read((await backups.list()).single.id))[4],
      isNotNull,
    );
  });

  test('a removal that fails is reported with what is left', () async {
    deleteError = ApiException(message: 'down', statusCode: 500);
    final outcome = await writer.settle([await reviewItem(account, 4)]);
    expect((outcome.done, outcome.failed), (0, 1));
    expect(outcome.error, isA<ApiException>());
    expect(outcome.account![4], isNotNull);
  });

  test('a removal that failed on its answer only still counts', () async {
    final item = await reviewItem(account, 4);
    deleteError = NetworkException(message: 'timed out', code: 'TIMEOUT');
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) account.entries.remove(4);
    };
    final outcome = await writer.settle([item]);
    expect((outcome.done, outcome.failed), (1, 0));
    expect(outcome.error, isNull);
  });

  test('a lost connection stops the removals that are left', () async {
    final items = [
      await reviewItem(account, 1, into: 9),
      await reviewItem(account, 2, into: 10),
    ];
    deleteError = NetworkException(message: 'offline');
    final outcome = await writer.settle(items);
    expect(log.where((l) => l.startsWith('delete')), ['delete 1']);
    expect(outcome.failed, 2);
  });
}
