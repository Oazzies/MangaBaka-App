import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_form.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_lists_sheet.dart';

import '../../support/test_app.dart';
import 'support/sample_review.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<ImportReview> open(WidgetTester tester) async {
    final shown = review([
      entry(1, lists: ['Later']),
    ], library: account({}));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Material(child: ImportListsSheet(review: shown)),
      ),
    );
    await tester.pumpAndSettle();
    return shown;
  }

  /// Lists are private unless the switch in the form says otherwise.
  Future<void> make(
    WidgetTester tester,
    String name, {
    bool public = false,
  }) async {
    await tester.tap(key('import_lists_new'));
    await tester.pumpAndSettle();
    await tester.enterText(key('list_name_field'), name);
    final private = find.descendant(
      of: find.byType(LibraryListForm),
      matching: find.byType(Switch),
    );
    if (tester.widget<Switch>(private).value == public) {
      await tester.tap(private);
    }
    await tester.pump();
    await tester.tap(key('list_form_save'));
    await tester.pumpAndSettle();
  }

  testWidgets('refuses a new list with the name of one there is', (
    tester,
  ) async {
    final shown = await open(tester);
    await make(tester, ' favourites ');
    expect(key('list_form_save'), findsOneWidget);
    expect(shown.lists, isEmpty);
  });

  testWidgets('a list the file also names is public only while it is chosen', (
    tester,
  ) async {
    final shown = await open(tester);
    expect(shown.plan.publicLists, isEmpty);

    await make(tester, 'Later', public: true);
    expect(shown.plan.publicLists, {'later'});

    await tester.tap(key('import_list_Later'));
    await tester.pumpAndSettle();
    expect(shown.useFileLists, isTrue);
    expect(shown.plan.publicLists, isEmpty);

    await tester.tap(key('import_list_Later'));
    await tester.pumpAndSettle();
    expect(shown.plan.publicLists, {'later'});
  });
}
