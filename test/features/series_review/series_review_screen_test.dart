import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_screen.dart';

import '../../support/test_app.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/fake_series_review.dart';

void main() {
  late Directory folder;
  late FakeReviewDeps deps;

  setUp(() async {
    await setUpEnvironment(const Environment());
    DesktopLayout.debugOverride = false;
    folder = Directory.systemTemp.createTempSync('mb_review');
    deps = FakeReviewDeps.sample(folder: folder);
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 2000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMbDrawer<void>(
              context: context,
              builder: (_) => SeriesReviewScreen(deps: () => deps),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String name) async {
    await tester.ensureVisible(key(name));
    await tester.pump();
    await tester.tap(key(name));
    await settle(tester);
  }

  /// The backup is a real file, which takes as long as the disk needs.
  Future<void> finished(WidgetTester tester) async {
    bool isWriting() =>
        deps.writeGate == null && find.byType(MbSpinner).evaluate().isNotEmpty;
    for (var i = 0; i < 20 && isWriting(); i++) {
      await settle(tester);
    }
  }

  Future<void> confirm(WidgetTester tester) async {
    await tap(tester, 'list_confirm_action');
    await finished(tester);
  }

  testWidgets('asks before it moves a series', (tester) async {
    await open(tester);
    await tap(tester, 'review_settle_2');
    expect(find.textContaining('The old entry is removed'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(deps.account.batches, isEmpty);
    expect(deps.account.entries, contains(2));

    await tap(tester, 'review_settle_2');
    await confirm(tester);
    expect(deps.account.entries, isNot(contains(2)));
    expect(deps.account.entries[12]!['progress_chapter'], 120);
    expect(key('review_2'), findsNothing);
    expect(key('review_3'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('moves all that only need moving', (tester) async {
    await open(tester);
    await tap(tester, 'review_move_all');
    expect(find.text('MOVE 2 SERIES?'), findsOneWidget);
    expect(find.textContaining('The old entries are removed'), findsOneWidget);
    await confirm(tester);
    expect(
      deps.account.entries.keys,
      unorderedEquals(const [1, 4, 11, 12, 13]),
    );
    expect(key('review_move_all'), findsNothing);
    expect(deps.refreshes, 1);
    await disposeApp(tester);
  });

  testWidgets('combines once every difference is settled', (tester) async {
    await open(tester);
    expect(find.text('2 LEFT TO CHOOSE'), findsOneWidget);
    await tap(tester, 'review_settle_1');
    expect(key('list_confirm_action'), findsNothing);

    await tap(tester, 'review_1_rating_current');
    expect(find.text('1 LEFT TO CHOOSE'), findsOneWidget);
    await tap(tester, 'review_1_note_both');
    await tap(tester, 'review_settle_1');
    await confirm(tester);

    final combined = deps.account.entries[11]!;
    expect(combined['progress_chapter'], 40);
    expect(combined['rating'], 70);
    expect(combined['note'], 'new note\n\nold note');
    expect(deps.account.entries, isNot(contains(1)));
    await disposeApp(tester);
  });

  testWidgets('says which lists do not fit before it combines', (tester) async {
    deps.account.entries[11]!['list_ids'] = [for (var i = 0; i < 25; i++) i];
    deps.account.entries[1]!['list_ids'] = [for (var i = 30; i < 40; i++) i];
    await open(tester);
    await tap(tester, 'review_side_1_current');
    await tap(tester, 'review_settle_1');
    expect(find.textContaining('5 lists of the old entry'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a column name keeps that whole side', (tester) async {
    await open(tester);
    await tap(tester, 'review_side_1_current');
    await tap(tester, 'review_settle_1');
    await confirm(tester);
    expect(deps.account.entries[11]!['progress_chapter'], 12);
    expect(deps.account.entries[11]!['note'], 'new note');
    expect(deps.account.entries, isNot(contains(1)));
    await disposeApp(tester);
  });

  testWidgets('a removed series can be kept or removed', (tester) async {
    await open(tester);
    await tap(tester, 'review_keep_4');
    expect(key('review_4'), findsNothing);
    expect(deps.account.entries, contains(4));
    await disposeApp(tester);

    await open(tester);
    await tap(tester, 'review_settle_4');
    await confirm(tester);
    expect(deps.account.entries, isNot(contains(4)));
    await disposeApp(tester);
  });

  testWidgets('a failure is said, and the series stays', (tester) async {
    await open(tester);
    deps.deleteError = NetworkException(message: 'x', code: 'NETWORK_ERROR');
    await tap(tester, 'review_settle_4');
    await confirm(tester);
    expect(find.text("1 series couldn't be updated"), findsOneWidget);
    expect(key('review_4'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('one that changed elsewhere is left alone', (tester) async {
    await open(tester);
    deps.account.entries[4]!['progress_chapter'] = 9;
    await tap(tester, 'review_settle_4');
    await confirm(tester);
    expect(
      find.text('1 changed in the meantime and was left alone'),
      findsOneWidget,
    );
    expect(deps.account.entries, contains(4));
    await disposeApp(tester);
  });

  testWidgets('can not be left while it writes', (tester) async {
    await open(tester);
    final gate = deps.writeGate = Completer<void>();
    await tap(tester, 'review_settle_2');
    await confirm(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(SeriesReviewScreen), findsOneWidget);
    await tap(tester, 'review_keep_4');
    expect(key('review_4'), findsOneWidget);

    deps.writeGate = null;
    gate.complete();
    await finished(tester);
    expect(key('review_2'), findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(SeriesReviewScreen), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('retries what could not be loaded', (tester) async {
    deps.catalog.isOffline = true;
    await open(tester);
    expect(key('review_4'), findsNothing);

    deps.catalog
      ..isOffline = false
      ..failing.add('4');
    await tap(tester, 'review_retry');
    expect(find.text("1 series couldn't be loaded"), findsOneWidget);
    expect(key('review_1'), findsOneWidget);

    deps.catalog.isOffline = true;
    await tap(tester, 'review_retry');
    expect(key('review_1'), findsOneWidget);

    deps.catalog
      ..isOffline = false
      ..failing.clear();
    await tap(tester, 'review_retry');
    expect(key('review_retry'), findsNothing);
    expect(key('review_4'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('says so when nothing is left', (tester) async {
    deps = FakeReviewDeps(account: deps.account, gone: const []);
    await open(tester);
    expect(find.text('Nothing left to review'), findsOneWidget);
    await disposeApp(tester);
  });
}
