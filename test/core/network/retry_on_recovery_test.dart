import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/network/retry_on_recovery.dart';

void main() {
  late ValueNotifier<BackendHealthStatus> status;
  late int retries;
  late bool helps;

  setUp(() {
    status = ValueNotifier(BackendHealthStatus.unknown);
    retries = 0;
    helps = true;
  });
  tearDown(() => status.dispose());

  Widget screen() => RetryOnRecovery(
    status: status,
    retry: () async {
      retries++;
      return helps;
    },
    child: const Text('screen'),
  );

  Future<void> outage(WidgetTester tester) async {
    status.value = BackendHealthStatus.down;
    await tester.pump();
    status.value = BackendHealthStatus.healthy;
    await tester.pump();
    await tester.pump();
  }

  testWidgets('retries once for each time the service comes back', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: screen()));
    status.value = BackendHealthStatus.healthy;
    await tester.pump();
    expect(retries, 0, reason: 'nothing was down');

    await outage(tester);
    expect(retries, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(retries, 1);

    await outage(tester);
    expect(retries, 2);
  });

  testWidgets('a screen opened during the outage retries too', (tester) async {
    status.value = BackendHealthStatus.down;
    await tester.pumpWidget(MaterialApp(home: screen()));
    status.value = BackendHealthStatus.healthy;
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('a hidden tab waits until it is shown', (tester) async {
    Widget tabs(int index) => MaterialApp(
      home: IndexedStack(
        index: index,
        children: [screen(), const Text('other')],
      ),
    );
    await tester.pumpWidget(tabs(1));
    await outage(tester);
    expect(retries, 0);

    await tester.pumpWidget(tabs(0));
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('a covered page waits until it is back in view', (tester) async {
    await tester.pumpWidget(MaterialApp(home: screen()));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Text('on top')),
    );
    await tester.pumpAndSettle();
    await outage(tester);
    expect(retries, 0);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(retries, 1);
  });

  testWidgets('skips one return after three retries that did not help', (
    tester,
  ) async {
    helps = false;
    await tester.pumpWidget(MaterialApp(home: screen()));
    final counts = <int>[];
    for (var i = 0; i < 5; i++) {
      await outage(tester);
      counts.add(retries);
    }
    expect(counts, [1, 2, 3, 3, 4]);
  });

  testWidgets('a retry that helped starts the count again', (tester) async {
    await tester.pumpWidget(MaterialApp(home: screen()));
    for (final outcome in [false, false, true, false, false]) {
      helps = outcome;
      await outage(tester);
    }
    expect(retries, 5);
  });
}
