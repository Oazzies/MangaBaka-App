import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/navigation/unsaved_changes.dart';

void main() {
  late int asked;
  late int done;
  late Completer<bool> answer;

  setUp(() {
    asked = 0;
    done = 0;
  });

  Future<bool> confirm() {
    asked++;
    answer = Completer();
    return answer.future;
  }

  Widget page({required bool changed}) => UnsavedChanges(
    confirmClose: changed ? confirm : null,
    child: const SizedBox(),
  );

  testWidgets('without changes it goes ahead at once', (tester) async {
    await tester.pumpWidget(page(changed: false));
    UnsavedChanges.askThen(() => done++);
    expect((asked, done), (0, 1));
  });

  testWidgets('goes ahead only after a yes', (tester) async {
    await tester.pumpWidget(page(changed: true));
    UnsavedChanges.askThen(() => done++);
    await tester.pump();
    expect((asked, done), (1, 0));
    answer.complete(false);
    await tester.pump();
    expect(done, 0);

    UnsavedChanges.askThen(() => done++);
    answer.complete(true);
    await tester.pump();
    expect((asked, done), (2, 1));
  });

  testWidgets('asks one question at a time', (tester) async {
    await tester.pumpWidget(page(changed: true));
    UnsavedChanges.askThen(() => done++);
    UnsavedChanges.askThen(() => done++);
    answer.complete(true);
    await tester.pump();
    expect((asked, done), (1, 1));
  });

  testWidgets('a closed page is not asked any more', (tester) async {
    await tester.pumpWidget(page(changed: true));
    await tester.pumpWidget(const SizedBox());
    UnsavedChanges.askThen(() => done++);
    expect((asked, done), (0, 1));
  });
}
