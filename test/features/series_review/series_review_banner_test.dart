import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_screen.dart';
import 'package:mangabaka_app/features/series_review/widgets/series_review_banner.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';
import 'support/review_fixtures.dart';

void main() {
  late StreamController<List<LibraryEntry>> entries;

  setUp(() async {
    await setUpEnvironment(const Environment());
    entries = StreamController.broadcast();
  });
  tearDown(() async {
    await entries.close();
    await tearDownEnvironment();
  });

  LibraryEntry entry(int id, String state) => LibraryEntry(
    id: '$id',
    series: catalogSeries(id, state: state),
    state: 'reading',
  );

  Future<void> show(WidgetTester tester, List<LibraryEntry> library) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(body: SeriesReviewBanner(entries: entries.stream)),
      ),
    );
    entries.add(library);
    await settle(tester);
  }

  testWidgets('stays away from a library without merged series', (
    tester,
  ) async {
    await show(tester, Fixtures.library(20));
    expect(find.byKey(const ValueKey('review_open')), findsNothing);
  });

  testWidgets('counts them, and leaves once they are dealt with', (
    tester,
  ) async {
    await show(tester, [
      entry(1, 'active'),
      entry(2, 'merged'),
      entry(3, 'deleted'),
    ]);
    expect(find.text('2 series need your review'), findsOneWidget);

    await tester.runAsync(() => SettingsManager().keepRemovedSeries('3'));
    await settle(tester);
    expect(find.text('1 series needs your review'), findsOneWidget);

    entries.add([entry(1, 'active'), entry(3, 'deleted')]);
    await settle(tester);
    expect(find.byKey(const ValueKey('review_open')), findsNothing);
  });

  testWidgets('goes when the session ends', (tester) async {
    await show(tester, [entry(2, 'merged')]);
    expect(find.byKey(const ValueKey('review_open')), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const Scaffold(body: SeriesReviewBanner(entries: null)),
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('review_open')), findsNothing);
  });

  testWidgets('opens the review', (tester) async {
    await show(tester, [entry(2, 'merged')]);
    await tester.tap(find.byKey(const ValueKey('review_open')));
    await settle(tester);
    expect(find.byType(SeriesReviewScreen), findsOneWidget);
    await disposeApp(tester);
  });
}
