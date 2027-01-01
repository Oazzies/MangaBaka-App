import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/series_quick_action_button.dart';

import '../library/library_crud_test_harness.dart';

class _Library extends Fake implements LibraryService {
  final sent = <int?>[];
  Completer<void>? answer;

  @override
  Future<void> updateLibraryEntryProgress(
    String seriesId, {
    int? progressChapter,
    int? progressVolume,
  }) async {
    sent.add(progressChapter);
    await answer?.future;
  }
}

void main() {
  final h = LibraryCrudTestHarness();
  final series = Series.fromJson({
    'id': 42,
    'title': 'Series 42',
    'state': 'active',
    'total_chapters': '100',
  });

  setUp(() async {
    await h.setUp();
    await h.seedEntry('42', chapter: 10, totalChapters: '100');
  });
  tearDown(h.tearDown);

  /// Runs [body] with the button on the local copy, and a server that answers after [latency].
  Future<void> withButton(
    WidgetTester tester,
    Future<void> Function() body, {
    required Duration latency,
    bool Function(int chapter)? refuses,
  }) => h.withServer(
    (request) async {
      await Future<void>.delayed(latency);
      final chapter = jsonDecode(request.body)['progress_chapter'] as int;
      return http.Response('{}', refuses?.call(chapter) ?? false ? 400 : 200);
    },
    () async {
      final entries = h.service.watchEntryFromDb('42');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StreamBuilder<LibraryEntry?>(
              stream: entries,
              builder: (_, entry) => SeriesQuickActionButton(
                series: series,
                entry: entry.data,
                library: h.service,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await body();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    },
  );

  Future<void> pass(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 10) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  List<Object?> sent() => [
    for (final r in h.requests) jsonDecode(r.body)['progress_chapter'],
  ];

  for (final gap in const [50, 150, 250, 500]) {
    testWidgets('every tap counts, $gap ms apart on a slow connection', (
      tester,
    ) async {
      await withButton(tester, () async {
        for (var tap = 1; tap <= 6; tap++) {
          await tester.tap(find.text('+1'));
          await pass(tester, gap);
          expect(find.text('${10 + tap} / 100'), findsOneWidget);
        }
        await pass(tester, 4000);
        expect(find.text('16 / 100'), findsOneWidget);
        expect(sent(), [11, 12, 13, 14, 15, 16]);
      }, latency: const Duration(milliseconds: 400));
    });
  }

  testWidgets('a refused tap does not take the ones after it back', (
    tester,
  ) async {
    await withButton(
      tester,
      () async {
        for (var tap = 1; tap <= 3; tap++) {
          await tester.tap(find.text('+1'));
          await pass(tester, 150);
        }
        await pass(tester, 500);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('13 / 100'), findsOneWidget);
        await pass(tester, 1500);
        expect(find.text('13 / 100'), findsOneWidget);
        expect(sent(), [11, 12, 13]);
      },
      latency: const Duration(milliseconds: 400),
      refuses: (chapter) => chapter == 12,
    );
  });

  testWidgets('a refused last tap goes back to what was saved', (tester) async {
    await withButton(
      tester,
      () async {
        await tester.tap(find.text('+1'));
        await pass(tester, 50);
        await tester.tap(find.text('+1'));
        await pass(tester, 1500);
        expect(find.text('11 / 100'), findsOneWidget);
        await tester.tap(find.text('+1'));
        await pass(tester, 50);
        expect(sent(), [11, 12, 12]);
      },
      latency: const Duration(milliseconds: 300),
      refuses: (chapter) => chapter == 12,
    );
  });

  Future<void> showAt(WidgetTester tester, _Library library, int chapter) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeriesQuickActionButton(
              series: series,
              entry: LibraryEntry(
                id: '1',
                state: 'reading',
                progressChapter: chapter,
                series: series,
              ),
              library: library,
            ),
          ),
        ),
      );

  testWidgets('a tap counts on before the list shows the one before it', (
    tester,
  ) async {
    final library = _Library();
    Future<void> show(int chapter) => showAt(tester, library, chapter);
    await show(10);
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    expect(find.text('11 / 100'), findsOneWidget);
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    expect(library.sent, [11, 12]);

    await show(12);
    await show(60);
    expect(find.text('60 / 100'), findsOneWidget);
  });

  testWidgets('an edit that went further while a tap waits is shown', (
    tester,
  ) async {
    final library = _Library()..answer = Completer();
    await showAt(tester, library, 10);
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    await showAt(tester, library, 99);
    library.answer!.complete();
    await tester.pumpAndSettle();
    expect(find.text('99 / 100'), findsOneWidget);
  });
}
