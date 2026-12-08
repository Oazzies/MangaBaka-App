import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/widgets/tags_placeholder.dart';

void main() {
  testWidgets('fits the card on a narrow phone', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SizedBox(width: 320, child: TagsPlaceholder())),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
