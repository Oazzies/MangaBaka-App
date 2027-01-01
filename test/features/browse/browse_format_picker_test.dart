import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/browse/models/browse_chart.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/browse_format_picker.dart';

void main() {
  testWidgets('a screen reader stops once at each format', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1400, 400);
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BrowseFormatPicker(
            selected: BrowseFormat.values[1],
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
      [
        for (final format in BrowseFormat.values)
          LocalizationService().translate(format.labelKey).toUpperCase(),
      ],
    );
    handle.dispose();
  });
}
