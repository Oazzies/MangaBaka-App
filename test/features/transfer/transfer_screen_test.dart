import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/lists/widgets/sign_in_prompt.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/screens/resolve_conflicts_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../../support/test_app.dart';
import 'support/fake_account.dart';
import 'support/fake_transfer.dart';

Series _series(int id, String title) =>
    Series.fromJson({'id': '$id', 'title': title, 'state': 'active'});

void main() {
  late Directory folder;
  late FakeAccount account;
  late FakeTransferFiles files;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('mb_transfer');
    await setUpEnvironment(const Environment());
    DesktopLayout.debugOverride = false;
    files = FakeTransferFiles();
    account = FakeAccount(
      entries: {
        1: {'state': 'reading', 'progress_chapter': 40, 'note': 'mine'},
        2: {'state': 'reading'},
      },
      lists: {5: 'Favourites'},
    );
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  final berserk = _series(1, 'Berserk');
  final monster = _series(2, 'Monster');
  final akira = _series(3, 'Akira');
  final others = [_series(4, 'Pluto'), _series(5, 'Pluto (Novel)')];

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<FakeTransferDeps> open(
    WidgetTester tester, {
    bool signedIn = true,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    final deps = FakeTransferDeps(
      account: account,
      folder: folder,
      signedIn: signedIn,
      series: [berserk, monster, akira, ...others],
      titles: {
        'Akira': [akira],
        'Plu': others,
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMbDrawer<void>(
              context: context,
              builder: (_) => TransferScreen(deps: () => deps, files: files),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    return deps;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Berserk differs, Monster gains a chapter, Akira is new, Plu can be two series.
  Future<void> openFile(WidgetTester tester) async {
    files.answer(
      'library.json',
      jsonEncode({
        'entries': [
          _entry(1, 'Berserk', {'state': 'completed', 'progress_chapter': 60}),
          _entry(2, 'Monster', {'state': 'reading', 'progress_chapter': 9}),
          _entry(null, 'Akira', {'state': 'dropped'}),
          _entry(null, 'Plu', {'state': 'paused'}),
        ],
      }),
    );
    await tap(tester, key('source_mangaBaka'));
    expect(key('review_import'), findsOneWidget);
  }

  /// Writing goes through real files, step by step.
  Future<void> finished(WidgetTester tester) async {
    for (var i = 0; i < 20 && key('done_close').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(key('done_close'), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('imports what was agreed to and can undo it', (tester) async {
    final deps = await open(tester);
    final before = jsonEncode(account.entries[1]);
    await openFile(tester);
    expect(account.writes, 0);

    await tap(tester, key('attention_conflict'));
    expect(find.byType(ResolveConflictsScreen), findsOneWidget);
    await tap(tester, key('resolve_furthest'));
    await tap(tester, key('resolve_done'));

    await tap(tester, key('import_row_3'));
    await tap(tester, key('candidate_4'));
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tap(tester, key('review_import'));
    await finished(tester);
    expect(account.entries[1]!['progress_chapter'], 60);
    expect(account.entries[1]!['note'], 'mine');
    expect(account.entries[2]!['progress_chapter'], 9);
    expect(account.entries[3]!['state'], 'dropped');
    expect(account.entries[4]!['state'], 'paused');
    expect(deps.refreshes, 1);

    await tap(tester, key('done_undo'));
    await tap(tester, key('list_confirm_action'));
    for (var i = 0; i < 20 && key('source_aniList').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(account.entries.keys, [1, 2]);
    final after = {...account.entries[1]!}..remove('updated_at');
    expect(after, (jsonDecode(before) as Map)..remove('updated_at'));
    expect(key('source_aniList'), findsOneWidget);
    await close(tester);
  });

  testWidgets('leaves an open conflict alone, after saying so', (tester) async {
    await open(tester);
    await openFile(tester);

    await tap(tester, key('review_import'));
    expect(account.writes, 0, reason: 'it asks first');
    await tap(tester, key('list_confirm_action'));
    await finished(tester);
    expect(account.entries[1]!['state'], 'reading');
    expect(account.entries[1]!['progress_chapter'], 40);

    await tap(tester, key('done_report'));
    final report = utf8.decode(files.saved.values.single);
    expect(report, contains('Berserk,conflict not resolved'));
    expect(report, contains('Plu,several possible series'));
    await close(tester);
  });

  testWidgets('writes nothing when the backup fails', (tester) async {
    final deps = await open(tester);
    await openFile(tester);
    deps.backupsFail = true;

    await tap(tester, key('review_import'));
    await tap(tester, key('list_confirm_action'));
    await settle(tester);
    expect(account.writes, 0);
    expect(account.batches, isEmpty);
    expect(find.textContaining('Nothing was imported'), findsOneWidget);
    expect(key('review_import'), findsOneWidget);
    await close(tester);
  });

  testWidgets('another file can be picked right after leaving one', (
    tester,
  ) async {
    final deps = await open(tester);
    deps.matchGate = Completer<void>();
    files.answer('titles.txt', 'Akira\nPlu');
    await tap(tester, key('source_mangaBaka'));
    expect(key('review_import'), findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);

    files.asked = null;
    await tap(tester, key('source_mangaBaka'));
    expect(files.asked, isNotNull);
    deps.matchGate!.complete();
    await close(tester);
  });

  testWidgets('asks before the review is thrown away', (tester) async {
    await open(tester);
    await openFile(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(key('review_import'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tap(tester, key('list_confirm_action'));
    expect(key('source_aniList'), findsOneWidget);
    await close(tester);
  });

  testWidgets('puts the import on a list, also a new one', (tester) async {
    await open(tester);
    await openFile(tester);
    await tap(tester, key('transfer_lists'));
    await tap(tester, key('import_list_Favourites'));
    await tap(tester, key('import_lists_new'));
    expect(find.byType(AdaptiveFormPage), findsOneWidget);
    await tester.enterText(key('list_name_field'), 'From my old app');
    await tap(tester, key('list_form_save'));
    await tap(tester, find.text('DONE'));

    await tap(tester, key('review_import'));
    await tap(tester, key('list_confirm_action'));
    await finished(tester);
    final made = account.lists.entries
        .singleWhere((e) => e.value == 'From my old app')
        .key;
    expect(account.entries[3]!['list_ids'], unorderedEquals([5, made]));
    expect(account.privateLists, isEmpty);
    await close(tester);
  });

  testWidgets('pastes with the button on the surface', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': 'Akira'} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester);
    await tap(tester, key('transfer_paste_button'));
    await tap(tester, key('transfer_paste_go'));
    expect(key('review_added'), findsOneWidget);
    expect(key('transfer_add_as'), findsOneWidget);
    await close(tester);
  });

  testWidgets('exports the account to a file', (tester) async {
    await open(tester);
    await tap(tester, key('transfer_tab_export'));
    await tap(tester, key('export_plain'));
    await tap(tester, key('export_save'));
    expect(
      utf8.decode(files.saved.values.single).trim().split('\n'),
      unorderedEquals(['Berserk', 'Monster']),
    );
    await close(tester);
  });

  testWidgets('asks to sign in first', (tester) async {
    await open(tester, signedIn: false);
    expect(find.byType(SignInPrompt), findsOneWidget);
    expect(key('source_aniList'), findsNothing);
    await close(tester);
  });
}

Map<String, Object?> _entry(int? id, String title, Map<String, Object?> v) => {
  'entry': v,
  if (id != null) 'source': {'mangabaka': id},
  'titles': {'primary': title},
};
