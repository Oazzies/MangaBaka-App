import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/mock_series_data.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series/mixins/series_detail_actions_mixin.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/note_editor_dialog.dart';

import '../../support/test_app.dart';

/// Every save waits until the test answers it.
class _Library extends Fake implements LibraryService {
  final saves = <(String?, Completer<void>)>[];

  @override
  Future<void> updateLibraryEntryNote(String seriesId, String? note) {
    final answer = Completer<void>();
    saves.add((note, answer));
    return answer.future;
  }
}

class _Page extends StatefulWidget {
  const _Page(this.library);
  final _Library library;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with SeriesDetailActionsMixin<_Page> {
  @override
  LibraryService get libraryService => widget.library;
  @override
  Series get series => mockSeries222;
  @override
  bool isAdding = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => showUpdateNoteDialog(
        LibraryEntry(
          id: '1',
          state: 'reading',
          note: 'old',
          series: mockSeries222,
        ),
      ),
      child: const Text('open'),
    ),
  );
}

void main() {
  late _Library library;

  setUp(() async {
    await setUpEnvironment(const Environment());
    library = _Library();
  });
  tearDown(tearDownEnvironment);

  String tr(String key) => LocalizationService().translate(key);
  final editor = find.byType(NoteEditorDialog);

  void resize(WidgetTester tester, Size size) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
  }

  /// Leaves [text] in the editor with its save under way.
  Future<void> save(WidgetTester tester, String text) async {
    await tester.pumpWidget(
      MaterialApp(
        // Each tab has a navigator of its own, and a dialog opens above it.
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => _Page(library))),
              child: const Text('page'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.text(tr('save')));
    await tester.pump();
  }

  for (final (form, size) in const [
    ('dialog', Size(800, 600)),
    ('page', Size(390, 844)),
  ]) {
    testWidgets('a note that could not be saved stays in the $form', (
      tester,
    ) async {
      resize(tester, size);
      final error = find.descendant(
        of: editor,
        matching: find.text(tr('failed_to_update')),
      );
      await save(tester, 'a long new note');
      expect(
        find.byType(AdaptiveFormPage),
        form == 'page' ? findsOneWidget : findsNothing,
      );
      library.saves.single.$2.completeError(Exception('offline'));
      await tester.pumpAndSettle();

      expect(error, findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('a long new note'), findsOneWidget);

      await tester.tap(find.text(tr('save')));
      await tester.pump();
      expect(error, findsNothing);
      expect(library.saves.last.$1, 'a long new note');
      library.saves.last.$2.complete();
      await tester.pumpAndSettle();
      expect(editor, findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  }

  for (final reopened in [false, true]) {
    testWidgets(
      'a save that fails after leaving is still told, reopened $reopened',
      (tester) async {
        resize(tester, const Size(390, 844));
        await save(tester, 'new');
        await tester.tap(find.text(tr('cancel')));
        await tester.pumpAndSettle();
        if (reopened) {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }
        library.saves.single.$2.completeError(Exception('offline'));
        await tester.pump();
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.text(tr('failed_to_update')),
          ),
          findsOneWidget,
        );
        await tester.pumpAndSettle(const Duration(seconds: 4));
      },
    );
  }

  testWidgets('Save waits for its answer and is not sent twice', (
    tester,
  ) async {
    await save(tester, 'new');
    expect(editor, findsOneWidget);
    await tester.tap(find.text(tr('save')), warnIfMissed: false);
    await tester.pump();
    expect(library.saves, hasLength(1));
    library.saves.single.$2.complete();
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
  });

  testWidgets('leaving while it saves closes the editor only', (tester) async {
    await save(tester, 'new');
    await tester.tap(find.text(tr('cancel')));
    await tester.pump(const Duration(milliseconds: 20));
    library.saves.single.$2.complete();
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('what is typed while it saves is not closed away', (
    tester,
  ) async {
    await save(tester, 'new');
    await tester.enterText(find.byType(TextField), 'new and more');
    library.saves.single.$2.complete();
    await tester.pumpAndSettle();
    expect(find.text('new and more'), findsOneWidget);
  });
}
