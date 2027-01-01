import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

import '../../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => DesktopLayout.debugOverride = false);
  tearDown(() => DesktopLayout.debugOverride = null);

  Future<void> pump(
    WidgetTester tester,
    String value, {
    required bool expand,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: Row(
              children: [
                Flexible(
                  child: MbDropdown<int>(
                    label: 'Sort',
                    icon: Icons.sort_rounded,
                    value: 0,
                    options: [(0, value)],
                    expand: expand,
                    showLabel: false,
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Rect arrow(WidgetTester tester) =>
      tester.getRect(find.byIcon(Icons.keyboard_arrow_down_rounded));

  testWidgets('a wide dropdown gives its text all the room', (tester) async {
    const value = 'Recently updated stacks';
    await pump(tester, value, expand: true);
    final text = tester.renderObject<RenderParagraph>(find.text(value));
    expect(text.didExceedMaxLines, isFalse);
    final wide = arrow(tester);

    await pump(tester, 'New', expand: true);
    expect(arrow(tester), wide, reason: 'the arrow stays at the end');

    await pump(tester, '$value $value', expand: true);
    expect(arrow(tester), wide);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow dropdown stays as wide as its text', (tester) async {
    await pump(tester, 'New', expand: false);
    final short = tester.getSize(find.byType(MbDropdown<int>)).width;
    await pump(tester, 'Recently updated', expand: false);
    expect(
      tester.getSize(find.byType(MbDropdown<int>)).width,
      greaterThan(short),
    );
  });
}
