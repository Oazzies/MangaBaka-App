import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_shell.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_suggestions_panel.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  final field = find.byType(SearchBarShell);
  final panel = find.byType(SearchSuggestionsPanel);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<GhostTextEditingController> open(
    WidgetTester tester, {
    bool above = false,
  }) async {
    final text = GhostTextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SearchBarShell(
              controller: text,
              onChanged: (_) {},
              suggestionsAbove: above,
              genreLabel: (genre) => 'Label of $genre',
              requestSuggestions: (query, onResults) => onResults([
                for (var i = 0; i < 2; i++)
                  AutocompleteSeriesResult(
                    id: i,
                    title: 'Series $i',
                    type: 'manga',
                    genres: const ['slice_of_life', 'drama', 'comedy'],
                    thumbnailUrl: '',
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'ser');
    await settle(tester);
    return text;
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('suggestions hang under the field', (tester) async {
    await open(tester);
    final box = tester.getRect(field);
    expect(tester.getRect(panel).topLeft, box.bottomLeft + const Offset(0, 6));
    expect(tester.getRect(panel).width, box.width);
    await finish(tester);
  });

  testWidgets('their shadow has the corners of the panel', (tester) async {
    await open(tester);
    final shadow = tester.widget<Material>(
      find.ancestor(of: panel, matching: find.byType(Material)).first,
    );
    expect(shadow.elevation, greaterThan(0));
    expect(
      shadow.borderRadius,
      BorderRadius.circular(AppConstants.largeRadius),
    );
    await finish(tester);
  });

  testWidgets('or stand on it', (tester) async {
    await open(tester, above: true);
    final box = tester.getRect(field);
    expect(tester.getRect(panel).bottomLeft, box.topLeft - const Offset(0, 6));
    await finish(tester);
  });

  testWidgets('suggestions name their genres instead of showing the slug', (
    tester,
  ) async {
    await open(tester);
    expect(
      find.textContaining('Label of slice_of_life, Label of drama'),
      findsNWidgets(2),
    );
    await finish(tester);
  });

  testWidgets('a field emptied by its owner has none on the next focus', (
    tester,
  ) async {
    final text = await open(tester);
    FocusManager.instance.primaryFocus!.unfocus();
    text.clear();
    await settle(tester);
    expect(panel, findsNothing);

    await tester.tap(find.byType(EditableText));
    await settle(tester);
    expect(panel, findsNothing);
    await finish(tester);
  });
}
