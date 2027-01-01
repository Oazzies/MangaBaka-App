import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../../support/test_app.dart';
import 'support/fake_account.dart';
import 'support/fake_transfer.dart';
import 'support/sample_review.dart';

void main() {
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('mb_import_keys');
    await setUpEnvironment(const Environment());
    DesktopLayout.debugOverride = false;
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<void> tabTo(WidgetTester tester, Finder target) async {
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      final wanted = target.evaluate().single;
      var found = focused == wanted;
      focused?.visitAncestorElements((e) => !(found = found || e == wanted));
      if (found) return;
    }
    fail('Tab never reached $target');
  }

  testWidgets('a second Enter does not ask again once the import runs', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    final files = FakeTransferFiles()
      ..answer(
        'library.json',
        jsonEncode({
          'entries': [
            for (final (id, chapter) in [(1, 60), (2, 9)])
              {
                'entry': {'state': 'completed', 'progress_chapter': chapter},
                'source': {'mangabaka': id},
                'titles': {'primary': 'Series $id'},
              },
          ],
        }),
      );
    final deps = FakeTransferDeps(
      account: FakeAccount(
        entries: {
          1: {'state': 'reading', 'progress_chapter': 40},
        },
        lists: {},
      ),
      folder: folder,
      series: [series(1), series(2)],
    )..writeGate = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: TransferScreen(deps: () => deps, files: files),
      ),
    );
    await settle(tester);
    await tester.tap(key('source_mangaBaka'));
    await settle(tester);

    await tabTo(tester, key('review_import'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    await tabTo(tester, key('list_confirm_action'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    expect(key('review_import'), findsNothing);
    expect(key('list_confirm_action'), findsNothing);

    deps.writeGate!.complete();
    await settle(tester);
    await disposeApp(tester);
  });
}
