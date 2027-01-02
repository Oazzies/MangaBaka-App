import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_tap.dart';
import 'package:mangabaka_app/features/home_widget/screens/home_widget_navigation.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    final db = getIt<AppDatabase>();
    await db
        .into(db.seriesTable)
        .insertOnConflictUpdate(
          SeriesTableCompanion.insert(
            id: '900',
            title: 'Moon Court Apprentice',
            coverUrl: '',
            description: '',
            status: const Value('completed'),
            totalChapters: const Value('91'),
          ),
        );
    await db
        .into(db.libraryEntriesTable)
        .insertOnConflictUpdate(
          LibraryEntriesTableCompanion.insert(
            id: 'entry-900',
            seriesId: '900',
            state: 'reading',
            progressChapter: const Value(91),
          ),
        );
  });
  tearDown(tearDownEnvironment);

  Future<void> tapWidget(WidgetTester tester, WidgetTarget target) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: app, home: const Scaffold()),
    );
    // Not awaited: it ends once the question is answered.
    unawaited(HomeWidgetNavigation.open(app.currentContext!, target));
    await settle(tester);
  }

  String? shownSeries(WidgetTester tester) => tester
      .widgetList<SeriesDetailScreen>(find.byType(SeriesDetailScreen))
      .firstOrNull
      ?.series
      .id;

  testWidgets('a title opens its series', (tester) async {
    await tapWidget(tester, const WidgetTarget(seriesId: '900'));
    expect(shownSeries(tester), '900');
    expect(find.byType(AlertDialog), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('the check also asks whether it is completed', (tester) async {
    await tapWidget(
      tester,
      const WidgetTarget(seriesId: '900', isFinished: true),
    );
    expect(shownSeries(tester), '900');
    expect(find.byType(AlertDialog), findsOneWidget);
    await disposeApp(tester);
  });

  for (final id in const [null, 'gone']) {
    testWidgets('$id opens no series', (tester) async {
      await tapWidget(tester, WidgetTarget(seriesId: id));
      expect(shownSeries(tester), isNull);
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });
  }
}
