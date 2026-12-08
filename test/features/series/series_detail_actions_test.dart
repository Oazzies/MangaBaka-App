import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/widgets/state_selection_section.dart';

import 'series_detail_harness.dart';

void main() {
  late SeriesDetailFakes fakes;

  setUp(() async {
    fakes = await registerSeriesDetailFakes();
  });

  tearDown(() async {
    await fakes.db.close();
  });

  final bare = Series.fromJson({'id': '123', 'title': 'From autocomplete'});

  testWidgets('share uses the links of the fetched series', (tester) async {
    fakes.series.seriesResponse = Series.fromJson({
      'id': '123',
      'title': 'Fetched',
      'links': ['https://mangabaka.org/123'],
    });
    await tester.pumpWidget(
      MaterialApp(home: SeriesDetailScreen(series: bare)),
    );
    await tester.pumpAndSettle();

    tester
        .state<SeriesDetailScreenState>(find.byType(SeriesDetailScreen))
        .shareLink();
    await tester.pumpAndSettle();

    expect(find.text('no_sharing_link'), findsNothing);
    expect(find.text('copy_link'), findsOneWidget);
  });

  testWidgets('a failed state change goes back to the saved state', (
    tester,
  ) async {
    fakes.auth.isLoggedIn = true;
    fakes.library.currentEntry = LibraryEntry(
      id: '123',
      state: 'reading',
      series: bare,
    );
    fakes.library.stateError = Exception('offline');
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: SeriesDetailScreen(series: bare)),
    );
    await tester.pumpAndSettle();

    final section = find.byType(StateSelectionSection);
    await tester.ensureVisible(section);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: section, matching: find.text('READING')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('PAUSED').last);
    await tester.pumpAndSettle();

    expect(find.text('failed_to_update'), findsOneWidget);
    expect(
      find.descendant(of: section, matching: find.text('READING')),
      findsOneWidget,
    );
  });
}
