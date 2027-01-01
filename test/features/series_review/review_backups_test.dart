import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

import '../../support/test_app.dart';
import '../transfer/support/fake_account.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/review_fixtures.dart';

void main() {
  late Directory folder;
  late FakeAccount account;
  late BackupStore backups;
  late SeriesReviewWriter writer;

  setUp(() async {
    await setUpEnvironment(const Environment());
    DesktopLayout.debugOverride = false;
    folder = await Directory.systemTemp.createTemp('mb_review');
    account = FakeAccount(
      entries: {
        1: {'state': 'completed', 'progress_chapter': 40, 'note': 'mine'},
        2: {'progress_chapter': 7},
        3: {'progress_chapter': 12, 'note': 'other'},
        4: {'state': 'dropped'},
      },
    );
    backups = BackupStore(root: () async => folder, owner: () async => 'me');
    writer = SeriesReviewWriter(
      readAccount: () => account.reader.read(),
      backups: ReviewBackups(backups, () async => const {}),
      writer: AccountWriter(account.batch, pause: (_) async {}),
      deleteEntry: (id) async => account.entries.remove(int.parse(id)),
    );
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  group('one visit', () {
    test('makes one backup while nobody else changes the library', () async {
      await writer.settle([await reviewItem(account, 1, into: 9)]);
      await writer.settle([await reviewItem(account, 2, into: 3)]);
      await writer.settle([await reviewItem(account, 4)]);
      final saved = (await backups.list()).single;
      expect(
        (await backups.read(saved.id)).entries.keys,
        unorderedEquals([1, 2, 3, 4]),
      );
    });

    test('makes another one after a change from elsewhere', () async {
      await writer.settle([await reviewItem(account, 1, into: 9)]);
      account.entries[4]!['progress_chapter'] = 5;
      await writer.settle([await reviewItem(account, 4)]);
      final saved = await backups.list();
      expect(saved.length, 2);
      expect((await backups.read(saved.first.id))[4]!.values.chapter, 5);
    });
  });

  /// Combines 1 into 3 and takes that back in the list, after [meanwhile]. Waits for [said].
  Future<void> undoInList(
    WidgetTester tester, {
    required String said,
    void Function()? meanwhile,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 1600);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final item = await reviewItem(account, 1, into: 3);
      await writer.settle([item..choose(EntryField.note, ReviewSide.old)]);
    });
    meanwhile?.call();
    final deps = FakeTransferDeps(account: account, folder: folder);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: TransferScreen(deps: () => deps, files: FakeTransferFiles()),
      ),
    );
    final undo = find.byKey(const ValueKey('backup_undo'));
    for (var i = 0; i < 20 && undo.evaluate().isEmpty; i++) {
      await settle(tester);
    }
    await tester.ensureVisible(undo);
    await tester.tap(undo);
    await settle(tester);
    expect(find.text('UNDO COMBINING?'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('list_confirm_action')));
    for (var i = 0; i < 20 && find.text(said).evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(find.text(said), findsOneWidget);
  }

  testWidgets('the backup list says what it undoes', (tester) async {
    await undoInList(tester, said: 'Combining undone');
    expect(account.entries[3]!['note'], 'other');
    expect(account.entries, isNot(contains(1)));
    await disposeApp(tester);
  });

  testWidgets('the backup list never claims an undo that did nothing', (
    tester,
  ) async {
    await undoInList(
      tester,
      said: '1 changed since and was left alone',
      meanwhile: () => account.entries[3]!['progress_chapter'] = 99,
    );
    expect(find.text('Combining undone'), findsNothing);
    expect(account.entries[3]!['progress_chapter'], 99);
    await disposeApp(tester);
  });
}
