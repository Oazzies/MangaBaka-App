import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/logout_dialog.dart';

import '../../support/fake_services.dart';
import '../../support/fixtures.dart';

void main() {
  late FakeWaitingEdits edits;
  bool? answer;

  setUp(() {
    edits = FakeWaitingEdits();
    answer = null;
  });

  void leaveWaiting(EntryValues values) => edits.list.value = [
    WaitingEdit(series: Fixtures.library(1).single.series, values: values),
  ];

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                answer = await LogoutDialog.showLogoutConfirmationDialog(
                  context,
                  waitingEdits: edits,
                ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  final confirm = find.byType(FilledButton);
  bool canConfirm(WidgetTester tester) =>
      tester.widget<FilledButton>(confirm).enabled;

  testWidgets('with nothing waiting it only asks', (tester) async {
    await open(tester);
    expect(edits.sends, 0);
    expect(find.text('logout_sending'), findsNothing);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });

  testWidgets('sends what waits before the sign-out can be confirmed', (
    tester,
  ) async {
    final sent = Completer<void>();
    edits.onSend = () => sent.future;
    leaveWaiting({EntryEdit.chapter: 3});
    await open(tester);
    expect(find.text('logout_sending'), findsOneWidget);
    expect(canConfirm(tester), isFalse);
    final height = tester.getSize(find.byType(AlertDialog)).height;

    edits.list.value = const [];
    sent.complete();
    await tester.pumpAndSettle();
    expect(find.text('logout_sent'), findsOneWidget);
    expect(canConfirm(tester), isTrue);
    expect(tester.getSize(find.byType(AlertDialog)).height, height);
  });

  testWidgets('warns of what is lost when it cannot be sent in time', (
    tester,
  ) async {
    edits.onSend = () => Completer<void>().future;
    leaveWaiting({EntryEdit.chapter: 3, EntryEdit.rating: 80});
    await open(tester);
    await tester.pump(const Duration(seconds: 9));
    expect(canConfirm(tester), isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('logout_unsent'), findsOneWidget);

    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(answer, isFalse);
  });
}
