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
    UnsavedChanges.askThen(null, () => done++);
    expect((asked, done), (0, 1));
  });

  testWidgets('goes ahead only after a yes', (tester) async {
    await tester.pumpWidget(page(changed: true));
    UnsavedChanges.askThen(null, () => done++);
    await tester.pump();
    expect((asked, done), (1, 0));
    answer.complete(false);
    await tester.pump();
    expect(done, 0);

    UnsavedChanges.askThen(null, () => done++);
    answer.complete(true);
    await tester.pump();
    expect((asked, done), (2, 1));
  });

  testWidgets('asks one question at a time', (tester) async {
    await tester.pumpWidget(page(changed: true));
    UnsavedChanges.askThen(null, () => done++);
    UnsavedChanges.askThen(null, () => done++);
    answer.complete(true);
    await tester.pump();
    expect((asked, done), (1, 1));
  });

  testWidgets('a closed page is not asked any more', (tester) async {
    await tester.pumpWidget(page(changed: true));
    await tester.pumpWidget(const SizedBox());
    UnsavedChanges.askThen(null, () => done++);
    expect((asked, done), (0, 1));
  });

  testWidgets('a page that stays open is not asked', (tester) async {
    final inner = GlobalKey<NavigatorState>();
    final outer = GlobalKey<NavigatorState>();
    Route<void> route(Widget child) =>
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => child);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(
          key: outer,
          onGenerateRoute: (_) => route(
            Navigator(
              key: inner,
              onGenerateRoute: (_) => route(const SizedBox()),
            ),
          ),
        ),
      ),
    );
    unawaited(outer.currentState!.push(route(page(changed: true))));
    await tester.pumpAndSettle();
    UnsavedChanges.askThen(inner.currentState, () => done++);
    expect((asked, done), (0, 1));
    UnsavedChanges.askThen(outer.currentState, () => done++);
    expect((asked, done), (1, 1));
  });
}
