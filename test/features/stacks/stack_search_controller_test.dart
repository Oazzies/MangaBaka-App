import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_search_controller.dart';

void main() {
  const delay = AppConstants.debounceDelay;
  const tick = Duration(milliseconds: 1);

  testWidgets('a query lands once typing pauses for the debounce delay', (
    tester,
  ) async {
    final search = StackSearchController();
    addTearDown(search.dispose);
    final seen = <String>[];
    search.addListener(() => seen.add(search.value));
    search.onChanged('is');
    await tester.pump(delay - tick);
    search.onChanged('isekai ');
    await tester.pump(delay - tick);
    expect(seen, isEmpty);
    await tester.pump(tick);
    expect(seen, ['isekai']);
  });

  testWidgets('clearing is immediate and drops a pending query', (
    tester,
  ) async {
    final search = StackSearchController();
    addTearDown(search.dispose);
    search.onChanged('isekai');
    await tester.pump(delay);
    expect(search.value, 'isekai');
    search.onChanged('rom');
    search.onChanged('  ');
    expect(search.value, '');
    await tester.pump(delay * 2);
    expect(search.value, '');
  });

  testWidgets('submitting skips the wait', (tester) async {
    final search = StackSearchController();
    addTearDown(search.dispose);
    search.onChanged('isekai');
    search.submit('isekai');
    expect(search.value, 'isekai');
  });

  // The binding fails the test on a timer still pending at its end.
  testWidgets('dispose cancels a pending query', (tester) async {
    StackSearchController()
      ..onChanged('isekai')
      ..dispose();
  });
}
