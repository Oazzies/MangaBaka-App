import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_waiting_edits_button.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/edit_notices.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_button.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_sheet.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../../support/fake_services.dart';
import '../../../support/fixtures.dart';

void main() {
  late FakeWaitingEdits edits;
  late List<Series> series;

  setUp(() {
    DesktopLayout.debugOverride = false;
    edits = FakeWaitingEdits();
    series = [for (final e in Fixtures.library(3)) e.series];
  });
  tearDown(() => DesktopLayout.debugOverride = null);

  List<WaitingEdit> two() => [
    WaitingEdit(series: series[0], values: {EntryEdit.chapter: 12}),
    WaitingEdit(
      series: series[1],
      values: {EntryEdit.rating: 80, EntryEdit.state: 'paused'},
    ),
  ];

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(inkPalette, showTooltips: false),
      home: Scaffold(body: Center(child: child)),
    ),
  );

  final send = find.byKey(const ValueKey('waiting_edits_send'));

  testWidgets('the cloud only shows while something waits, with the number of '
      'changes', (tester) async {
    await pump(tester, WaitingEditsButton(edits: edits));
    expect(find.byIcon(WaitingEditsButton.icon), findsNothing);
    expect(tester.getSize(find.byType(WaitingEditsButton)), Size.zero);

    edits.list.value = two();
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    edits.list.value = const [];
    await tester.pump();
    expect(find.byIcon(WaitingEditsButton.icon), findsNothing);
  });

  testWidgets('lists the changes, and closes once all are sent', (
    tester,
  ) async {
    edits.list.value = two();
    await pump(tester, WaitingEditsButton(edits: edits));
    await tester.tap(find.byIcon(WaitingEditsButton.icon));
    await tester.pumpAndSettle();
    expect(find.text('chapters 12'), findsOneWidget);
    expect(find.text('paused · rating 80'), findsOneWidget);

    final sent = Completer<void>();
    edits.onSend = () => sent.future;
    await tester.tap(send);
    await tester.pump();
    expect(tester.widget<MbPrimaryButton>(send).busy, isTrue);

    edits.list.value = two().sublist(1);
    await tester.pump();
    expect(find.text('chapters 12'), findsNothing);
    edits.list.value = const [];
    sent.complete();
    await tester.pumpAndSettle();
    expect(find.byType(WaitingEditsList), findsNothing);
  });

  testWidgets('says so when not everything could be sent, without moving', (
    tester,
  ) async {
    edits.list.value = two();
    await pump(tester, WaitingEditsButton(edits: edits));
    await tester.tap(find.byIcon(WaitingEditsButton.icon));
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byType(WaitingEditsList));
    final problem = find.text('waiting_edits_not_sent').hitTestable();
    expect(problem, findsNothing);

    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(problem, findsOneWidget);
    expect(tester.widget<MbPrimaryButton>(send).busy, isFalse);
    expect(tester.getRect(find.byType(WaitingEditsList)), before);
  });

  testWidgets('desktop opens the same list', (tester) async {
    await pump(tester, DesktopWaitingEditsButton(edits: edits));
    expect(find.byIcon(WaitingEditsButton.icon), findsNothing);
    edits.list.value = two();
    await tester.pump();
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.byType(WaitingEditsList), findsOneWidget);
  });

  testWidgets('a message tells of the first change that waits, and names a '
      'refused one', (tester) async {
    final notices = StreamController<EditNotice>.broadcast();
    addTearDown(notices.close);
    edits.notices = notices.stream;
    await pump(tester, EditNotices(edits: edits, child: const SizedBox()));

    notices.add(const EditSavedOnDevice(isSignedIn: true));
    await tester.pumpAndSettle();
    expect(find.text('waiting_edit_saved'), findsOneWidget);
    expect(find.text('waiting_edit_saved_detail'), findsOneWidget);

    notices.add(const EditSavedOnDevice(isSignedIn: false));
    await tester.pumpAndSettle();
    expect(find.text('waiting_edit_saved_signed_out'), findsOneWidget);

    notices.add(EditRefused(series));
    await tester.pumpAndSettle();
    expect(find.text('waiting_edit_saved'), findsNothing);
    expect(find.text('waiting_edit_refused'), findsOneWidget);
  });

  test('names a few series and counts the rest', () {
    final many = [for (final e in Fixtures.library(5)) e.series];
    final titles = [for (final s in many.take(3)) s.title];
    expect(namesOf(many), '${titles.join(', ')}, +2');
    expect(namesOf(many.sublist(0, 2)), titles.take(2).join(', '));
  });

  test('names every kind of change', () {
    final l10n = LocalizationService();
    expect(
      describeEdits({
        EntryEdit.note: null,
        EntryEdit.priority: 30,
        EntryEdit.volume: null,
        EntryEdit.rating: null,
      }, l10n),
      'volumes 0 · rating_unrated · priority priority_high · notes',
    );
  });
}
