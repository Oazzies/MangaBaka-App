import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/series/widgets/series_my_list_card.dart';
import 'package:mangabaka_app/features/series/widgets/series_priority_row.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<List<ReadingPriority>> pumpCard(
    WidgetTester tester, {
    required String state,
    int priority = 20,
  }) async {
    final set = <ReadingPriority>[];
    final series = Fixtures.series(1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SeriesMyListCard(
              series: series,
              entry: LibraryEntry(
                id: 'e1',
                state: state,
                priority: priority,
                series: series,
              ),
              l10n: LocalizationService(),
              onStateChanged: (_) async => true,
              onUpdatePriority: (level) async {
                set.add(level);
                return true;
              },
              onUpdateChapter: () {},
              onUpdateVolume: () {},
              onUpdateRating: () {},
              onUpdateNote: () {},
            ),
          ),
        ),
      ),
    );
    return set;
  }

  Finder pill(ReadingPriority level) =>
      find.byKey(ValueKey('priority_${level.name}'));

  testWidgets('a tap on another level sets it, on the same one nothing', (
    tester,
  ) async {
    final set = await pumpCard(tester, state: 'plan_to_read', priority: 30);
    expect(
      [
        for (final level in ReadingPriority.values)
          tester.widget<MbPill>(pill(level)).selected,
      ],
      [false, false, true],
    );

    await tester.tap(pill(ReadingPriority.high));
    expect(set, isEmpty);
    await tester.tap(pill(ReadingPriority.low));
    expect(set, [ReadingPriority.low]);
    await disposeApp(tester);
  });

  Future<void> pumpRow(
    WidgetTester tester,
    ReadingPriority priority,
    Future<bool> Function(ReadingPriority) onChanged,
  ) => tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SeriesPriorityRow(
          priority: priority,
          color: Colors.white,
          onColor: Colors.black,
          onChanged: onChanged,
        ),
      ),
    ),
  );

  ReadingPriority shown(WidgetTester tester) => ReadingPriority.values
      .singleWhere((l) => tester.widget<MbPill>(pill(l)).selected!);

  testWidgets('a tap back before the first save is done also counts', (
    tester,
  ) async {
    final saves = <(ReadingPriority, Completer<bool>)>[];
    Future<bool> save(ReadingPriority level) {
      saves.add((level, Completer<bool>()));
      return saves.last.$2.future;
    }

    await pumpRow(tester, ReadingPriority.medium, save);
    await tester.tap(pill(ReadingPriority.high));
    await tester.pump();
    expect(shown(tester), ReadingPriority.high);
    await tester.tap(pill(ReadingPriority.medium));
    await tester.pump();
    expect(saves.map((s) => s.$1), [
      ReadingPriority.high,
      ReadingPriority.medium,
    ]);

    await pumpRow(tester, ReadingPriority.high, save);
    expect(shown(tester), ReadingPriority.medium);
    for (final (_, done) in saves) {
      done.complete(true);
    }
    await pumpRow(tester, ReadingPriority.medium, save);
    await tester.pump();
    expect(shown(tester), ReadingPriority.medium);

    await pumpRow(tester, ReadingPriority.low, save);
    expect(shown(tester), ReadingPriority.low, reason: 'set on the website');
    await disposeApp(tester);
  });

  testWidgets('a newer level from the website wins over a tap on its way', (
    tester,
  ) async {
    final saves = <(ReadingPriority, Completer<bool>)>[];
    Future<bool> save(ReadingPriority level) {
      saves.add((level, Completer<bool>()));
      return saves.last.$2.future;
    }

    await pumpRow(tester, ReadingPriority.medium, save);
    await tester.tap(pill(ReadingPriority.high));
    await pumpRow(tester, ReadingPriority.high, save);
    await pumpRow(tester, ReadingPriority.low, save);
    saves.single.$2.complete(true);
    await tester.pump();
    await tester.pump();
    expect(shown(tester), ReadingPriority.low);

    await tester.tap(pill(ReadingPriority.high));
    expect(saves.last.$1, ReadingPriority.high);
    expect(saves, hasLength(2));
    await disposeApp(tester);
  });

  testWidgets('a level saved before the entry shows it stays put', (
    tester,
  ) async {
    Future<bool> save(ReadingPriority level) async => true;
    await pumpRow(tester, ReadingPriority.medium, save);
    await tester.tap(pill(ReadingPriority.high));
    await tester.pump();
    await tester.pump();
    expect(shown(tester), ReadingPriority.high);
    await disposeApp(tester);
  });

  testWidgets('a refused level jumps back', (tester) async {
    final done = Completer<bool>();
    await pumpRow(tester, ReadingPriority.medium, (_) => done.future);
    await tester.tap(pill(ReadingPriority.high));
    await tester.pump();
    expect(shown(tester), ReadingPriority.high);
    done.complete(false);
    await tester.pump();
    await tester.pump();
    expect(shown(tester), ReadingPriority.medium);
    await disposeApp(tester);
  });

  testWidgets('every level stays readable in a narrow card', (tester) async {
    // The desktop card, then a small phone with large text.
    for (final (width, scale) in const [(240.0, 1.0), (296.0, 1.6)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: SeriesPriorityRow(
                  priority: ReadingPriority.medium,
                  color: Colors.white,
                  onColor: Colors.black,
                  onChanged: (_) async => true,
                ),
              ),
            ),
          ),
        ),
      );
      for (final level in ReadingPriority.values) {
        final label = tester.renderObject<RenderParagraph>(
          find.descendant(of: pill(level), matching: find.byType(RichText)),
        );
        expect(label.didExceedMaxLines, isFalse, reason: '$level at $width');
      }
    }
    await disposeApp(tester);
  });

  testWidgets('only a planned series has the choice', (tester) async {
    for (final state in const ['reading', 'considering', 'completed']) {
      await pumpCard(tester, state: state, priority: 30);
      expect(find.byType(SeriesPriorityRow), findsNothing, reason: state);
    }
    await disposeApp(tester);
  });
}
