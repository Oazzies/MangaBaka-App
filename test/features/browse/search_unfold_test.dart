import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_unfold.dart';

void main() {
  const bar = Key('bar');

  Future<void> pump(WidgetTester tester, {bool fromLeft = false}) =>
      tester.pumpWidget(
        Center(
          child: SizedBox(
            width: 300,
            height: 40,
            child: SearchUnfold(
              fromLeft: fromLeft,
              child: const SizedBox.expand(key: bar),
            ),
          ),
        ),
      );

  Rect shown(WidgetTester tester) {
    final clip = tester.widget<ClipPath>(find.byType(ClipPath));
    return clip.clipper!.getClip(const Size(300, 40)).getBounds();
  }

  testWidgets('it stands where the icon was from the first frame on', (
    tester,
  ) async {
    await pump(tester);
    expect(shown(tester), const Rect.fromLTWH(260, 0, 40, 40));
    expect(
      find.ancestor(of: find.byKey(bar), matching: find.byType(Opacity)),
      findsNothing,
      reason: 'the title is gone already, so a see-through bar is an empty one',
    );

    await tester.pumpAndSettle();
    expect(shown(tester), const Rect.fromLTWH(0, 0, 300, 40));
  });

  testWidgets('it opens to the right from an icon on the left', (tester) async {
    await pump(tester, fromLeft: true);
    expect(shown(tester), const Rect.fromLTWH(0, 0, 40, 40));
    await tester.pumpAndSettle();
  });
}
