import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_list_dialog.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_list_item.dart';

void main() {
  testWidgets('a long list keeps its order below what is picked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final names = [for (var i = 0; i < 46; i++) 'Genre $i'];
    List<String> shown() => [
      for (final item in tester.widgetList<FilterListItem>(
        find.byType(FilterListItem),
      ))
        item.name,
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FilterListDialog(
            title: 'Genres',
            searchHint: 'Search',
            items: [
              for (final name in names) {'value': name, 'label': name},
            ],
            idKey: 'value',
            nameKey: 'label',
            initialIncludes: const [],
            initialExcludes: const [],
            onApply: (_, _) {},
          ),
        ),
      ),
    );
    expect(shown(), names);

    await tester.tap(find.text('Genre 20'));
    await tester.pump();
    expect(shown(), ['Genre 20', ...names.where((n) => n != 'Genre 20')]);
  });
}
