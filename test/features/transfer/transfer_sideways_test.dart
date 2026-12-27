import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';
import 'support/fake_account.dart';
import 'support/fake_transfer.dart';
import 'support/sample_review.dart';

void main() {
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('mb_sideways');
    await setUpEnvironment(const Environment());
  });
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  for (final size in sidewaysPhones) {
    testWidgets('${size.width.round()}x${size.height.round()}: every field', (
      tester,
    ) async {
      turnSideways(tester, size);
      final deps = FakeTransferDeps(
        account: FakeAccount(entries: {}, lists: {}),
        folder: folder,
        series: [series(1), series(2)],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TransferScreen(deps: () => deps, files: FakeTransferFiles()),
        ),
      );
      await settle(tester);

      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await settle(tester);
      }

      await tap(key('source_aniList'));
      await typeSideways(tester, key('transfer_user'), 'someone');

      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester);
      final paste = key('transfer_paste');
      await tester.ensureVisible(paste);
      await settle(tester);
      await typeSideways(tester, paste, 'Somewhere else');
      await tap(key('transfer_paste_go'));

      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester);
      expect(key('review_import'), findsOneWidget);
      await tap(key('import_row_0'));
      await tap(key('row_search'));
      await typeSideways(tester, find.byType(TextField), 'Series');
      expectAboveKeyboard(
        tester,
        find.byType(SeriesPickRow).first,
        atLeast: 20,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
