import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/widgets/my_stacks_entry_card.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_card.dart';

import '../../support/test_app.dart';
import 'fake_stack_service.dart';
import 'stack_fixtures.dart';

class _Stacks extends FakeStacksService {
  final List<int> ids = [1];
  bool failing = false;

  @override
  Future<PagedList<StackSummary>> mine({int page = 1, int limit = 24}) async {
    if (failing) throw Exception('offline');
    return PagedList([
      for (final id in ids) StackSummary.fromJson(stackSummaryJson(id: id)),
    ], hasNext: false);
  }
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('the row follows the stacks, and keeps them when it cannot', (
    tester,
  ) async {
    final stacks = _Stacks();
    final changes = ValueNotifier(0);
    addTearDown(changes.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyStacksEntryCard(service: stacks, changes: changes),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(StackCard), findsOneWidget);

    Future<void> change(void Function() how) async {
      how();
      changes.value++;
      await tester.pump();
      await tester.pump();
    }

    await change(() => stacks.ids.add(2));
    expect(find.byType(StackCard), findsNWidgets(2));
    await change(() => stacks.failing = true);
    expect(find.byType(StackCard), findsNWidgets(2));
    await change(() {
      stacks
        ..failing = false
        ..ids.clear();
    });
    expect(find.byType(StackCard), findsNothing);
    expect(find.text('MY STACKS'), findsOneWidget);
    await disposeApp(tester);
  });
}
