import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> openFrom(WidgetTester tester, WorkDetailScreen screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('origin'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('origin'));
    await settle(tester);
  }

  Future<void> tapFirstCollection(WidgetTester tester) async {
    final title = find.text('Los Diarios de la Boticaria');
    await tester.scrollUntilVisible(
      title,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(title);
    await tester.pump();
    await tester.tap(title);
  }

  testWidgets('open series steps back to the series it came from', (
    tester,
  ) async {
    await openFrom(
      tester,
      const WorkDetailScreen(
        workId: WorkFixtures.fullId,
        originSeriesId: '1002',
      ),
    );

    await tester.tap(find.text('OPEN SERIES'));
    await settle(tester);

    expect(find.byType(WorkDetailScreen), findsNothing);
    expect(find.byType(SeriesDetailScreen), findsNothing);
    expect(find.text('origin'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the collection it came from is a step back', (tester) async {
    await openFrom(
      tester,
      WorkDetailScreen(
        workId: WorkFixtures.fullId,
        originCollectionId: WorkFixtures.collectionJson()['id'] as String,
      ),
    );

    await tapFirstCollection(tester);
    await settle(tester);

    expect(find.byType(WorkDetailScreen), findsNothing);
    expect(find.byType(CollectionDetailScreen), findsNothing);
    expect(find.text('origin'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('another collection still opens', (tester) async {
    await openFrom(
      tester,
      const WorkDetailScreen(
        workId: WorkFixtures.fullId,
        originCollectionId: 'elsewhere',
      ),
    );

    await tapFirstCollection(tester);
    await settle(tester);

    expect(find.byType(CollectionDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });
}
