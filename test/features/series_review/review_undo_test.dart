import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

import '../../support/test_app.dart';
import '../transfer/support/fake_account.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/review_fixtures.dart';

/// Undoing what a review did, and what an import did before one.
void main() {
  final offline = NetworkException(message: 'offline', code: 'NETWORK_ERROR');
  late Directory folder;
  late FakeAccount account;
  late BackupStore backups;
  late SeriesReviewWriter writer;
  Object? deleteError;

  setUp(() async {
    await setUpEnvironment(const Environment());
    folder = await Directory.systemTemp.createTemp('mb_review');
    deleteError = null;
    account = FakeAccount(
      entries: {
        1: {'state': 'completed', 'progress_chapter': 40, 'note': 'mine'},
        2: {'progress_chapter': 7},
        3: {'progress_chapter': 12, 'note': 'other'},
      },
    );
    backups = BackupStore(root: () async => folder, owner: () async => 'me');
    writer = SeriesReviewWriter(
      readAccount: () => account.reader.read(),
      backups: ReviewBackups(backups, () async => const {}),
      writer: AccountWriter(account.batch, pause: (_) async {}),
      deleteEntry: (id) async {
        if (deleteError case final error?) throw error;
        account.entries.remove(int.parse(id));
      },
    );
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  LibraryImporter importer() => LibraryImporter(
    reader: account.reader,
    backups: backups,
    writer: AccountWriter(account.batch, pause: (_) async {}),
    actions: account.actions,
  );

  /// Newest first, as the list offers them.
  Future<void> undoAll() async {
    for (final b in (await backups.list()).where((b) => b.canUndo)) {
      await importer().undo(b.id);
    }
  }

  /// With the old note, as that is nothing to decide ahead.
  Future<ReviewItem> decided(int old, {required int into}) async =>
      (await reviewItem(account, old, into: into))
        ..choose(EntryField.note, ReviewSide.old);

  Map<String, Object?> valuesOf(Object entry) =>
      {...entry is int ? account.entries[entry]! : entry as Map}
        ..remove('updated_at');

  test('a combined series gets its earlier values back', () async {
    final before = {...account.entries[3]!};
    final item = await reviewItem(account, 1, into: 3);
    item.choose(EntryField.note, ReviewSide.old);
    await writer.settle([item]);
    expect(account.entries[3]!['note'], 'mine');

    final backup = (await backups.list()).single;
    expect(backup.canUndo, isTrue);
    final undone = await importer().undo(backup.id);
    expect((undone.restored, undone.removed, undone.failed), (1, 0, 0));
    expect(account.entries[3], {
      ...before,
      'updated_at': account.entries[3]!['updated_at'],
    });
  });

  test('combining twice into one series undoes to where it began', () async {
    final before = {...account.entries[3]!};
    final first = await reviewItem(account, 1, into: 3);
    await writer.settle([first..choose(EntryField.note, ReviewSide.old)]);
    account.entries[2]!['rating'] = 50;
    final second = await reviewItem(account, 2, into: 3);
    await writer.settle([second..choose(EntryField.rating, ReviewSide.old)]);
    expect(account.entries[3]!['rating'], 50);

    await undoAll();
    expect(account.entries[3]!['rating'], before['rating']);
    expect(account.entries[3]!['note'], before['note']);
    expect(account.entries[3]!['progress_chapter'], 12);
  });

  test('a move is never undone, as the old entry cannot return', () async {
    await writer.settle([await reviewItem(account, 1, into: 9)]);
    expect((await backups.list()).single.canUndo, isFalse);
  });

  test('combining into a series moved just before can be undone', () async {
    await writer.settle([await reviewItem(account, 2, into: 9)]);
    await writer.settle([await reviewItem(account, 1, into: 9)]);
    expect(account.entries[9]!['progress_chapter'], 40);

    final undoable = (await backups.list()).where((b) => b.canUndo).single;
    await importer().undo(undoable.id);
    expect(account.entries[9]!['progress_chapter'], 7);
    expect(account.entries[9]!['state'], 'reading');
  });

  test('a combination the server refused leaves nothing to undo', () async {
    account.refused.add(3);
    final item = await reviewItem(account, 1, into: 3);
    item.choose(EntryField.note, ReviewSide.old);
    expect((await writer.settle([item])).failed, 1);
    expect((await backups.list()).any((b) => b.canUndo), isFalse);
  });

  group('cut short', () {
    /// Breaks the connection just before read number [read] of the account.
    void breakAt(int read) {
      var reads = 0;
      account.onRead = () {
        if (++reads == read) account.readError = offline;
      };
    }

    void repair() => account
      ..readError = null
      ..onRead = null;

    test('by a lost connection after the write, and finished later', () async {
      final before = {...account.entries[3]!};
      final item = await decided(1, into: 3);
      deleteError = offline;
      breakAt(3);
      await writer.settle([item]);
      expect(account.entries[3]!['progress_chapter'], 40);
      repair();
      deleteError = null;
      await writer.settle([await decided(1, into: 3)]);
      expect(account.entries, isNot(contains(1)));

      await undoAll();
      expect(valuesOf(3), valuesOf(before));
    });

    test('before the second of two reached the server', () async {
      final before = {...account.entries[3]!};
      account.entries[2]!['progress_chapter'] = 90;
      await writer.settle([await decided(1, into: 3)]);
      final second = await decided(2, into: 3);
      account.batchErrors.addAll([offline, offline, offline]);
      breakAt(2);
      expect((await writer.settle([second])).failed, 1);
      repair();
      expect(account.entries[3]!['progress_chapter'], 40);

      await undoAll();
      expect(valuesOf(3), valuesOf(before));
    });

    test('after the second of two was written', () async {
      final before = {...account.entries[3]!};
      account.entries[2]!['progress_chapter'] = 90;
      await writer.settle([await decided(1, into: 3)]);
      final second = await decided(2, into: 3);
      breakAt(2);
      expect((await writer.settle([second])).failed, 1);
      repair();
      expect(account.entries[3]!['progress_chapter'], 90);

      await undoAll();
      expect(valuesOf(3), valuesOf(before));
    });
  });

  test('a change from elsewhere meanwhile is never undone', () async {
    account.entries[5] = {
      ...account.entries[2]!,
      'series_id': 5,
      'progress_chapter': 8,
    };
    account.entries[6] = {...account.entries[2]!, 'series_id': 6, 'rating': 10};
    await writer.settle([await decided(1, into: 3)]);
    final item = await decided(5, into: 6);
    var reads = 0;
    account.onRead = () {
      if (++reads == 2) account.entries[3]!['progress_chapter'] = 41;
    };
    await writer.settle([item]);
    account.onRead = null;
    expect(account.entries[6]!['progress_chapter'], 8);

    await undoAll();
    expect(account.entries[3]!['progress_chapter'], 41);
    expect(account.entries[6]!['progress_chapter'], 7);
  });

  group('undoing an import from before the review', () {
    Future<String> importAs3(Map<String, Object?> values) async {
      final backup = await backups.save(
        await account.reader.read(),
        reason: BackupReason.beforeImport,
        series: const {},
      );
      final isNew = !account.entries.containsKey(3);
      await account.batch([
        {'series_id': 3, ...values},
      ], insertOnly: false);
      final write = PlannedWrite(
        seriesId: 3,
        title: 'Series 3',
        isNew: isNew,
        values: EntryValues.fromApi(values),
      ).withAfter((await account.reader.read())[3]);
      await backups.saveRecord(backup.id, ImportRecord(writes: [write]));
      return backup.id;
    }

    test('keeps what took over the old entry', () async {
      account.entries.remove(3);
      final import = await importAs3({
        'state': 'reading',
        'progress_chapter': 7,
      });
      await writer.settle([await reviewItem(account, 2, into: 3)]);
      expect(account.entries, isNot(contains(2)));

      final undone = await importer().undo(import);
      expect((undone.removed, undone.kept), (0, 1));
      expect(account.entries[3]!['progress_chapter'], 7);
    });

    test('does not wind back one that held everything already', () async {
      final import = await importAs3({'progress_chapter': 20});
      account.entries[2]!['progress_chapter'] = 20;
      await writer.settle([await reviewItem(account, 2, into: 3)]);
      expect((await importer().undo(import)).kept, 1);
      expect(account.entries[3]!['progress_chapter'], 20);
    });

    test('works when the combining never happened', () async {
      final import = await importAs3({'progress_chapter': 20});
      account.entries[2]!['progress_chapter'] = 90;
      final item = await reviewItem(account, 2, into: 3);
      account.batchErrors.addAll([offline, offline, offline]);
      var reads = 0;
      account.onRead = () {
        if (++reads == 2) account.readError = offline;
      };
      expect((await writer.settle([item])).failed, 1);
      account
        ..onRead = null
        ..readError = null;
      final undone = await importer().undo(import);
      expect((undone.restored, undone.kept), (1, 0));
      expect(account.entries[3]!['progress_chapter'], 12);
    });

    test('also after the combining itself was undone', () async {
      account.entries.remove(3);
      final import = await importAs3({
        'state': 'reading',
        'progress_chapter': 2,
      });
      await writer.settle([await reviewItem(account, 2, into: 3)]);
      final review = (await backups.list()).first;
      await importer().undo(review.id);
      expect(account.entries[3]!['progress_chapter'], 2);

      expect((await importer().undo(import)).kept, 1);
      expect(account.entries, contains(3));
    });
  });
}
