import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/selector_builder.dart';

class _Source extends ChangeNotifier {
  int selected = 0;
  int other = 0;

  void bump({bool selectedToo = false}) {
    other++;
    if (selectedToo) selected++;
    notifyListeners();
  }
}

void main() {
  testWidgets('rebuilds only when the selected value changes', (tester) async {
    final source = _Source();
    addTearDown(source.dispose);
    final seen = <int>[];

    await tester.pumpWidget(
      SelectorBuilder<int>(
        listenable: source,
        select: () => source.selected,
        builder: (_, value) {
          seen.add(value);
          return const SizedBox();
        },
      ),
    );

    source.bump();
    await tester.pump();
    source.bump(selectedToo: true);
    await tester.pump();

    expect(seen, [0, 1]);
  });

  testWidgets('follows a new listenable', (tester) async {
    final first = _Source();
    final second = _Source()..selected = 5;
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    int? last;

    Widget build(_Source source) => SelectorBuilder<int>(
      listenable: source,
      select: () => source.selected,
      builder: (_, value) {
        last = value;
        return const SizedBox();
      },
    );

    await tester.pumpWidget(build(first));
    await tester.pumpWidget(build(second));
    expect(last, 5);

    first.bump(selectedToo: true);
    await tester.pump();
    expect(last, 5);

    second.bump(selectedToo: true);
    await tester.pump();
    expect(last, 6);
  });
}
