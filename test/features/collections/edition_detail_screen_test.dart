import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/widgets/collection_card.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/widgets/mb_card.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
  }

  testWidgets('shows the edition the API returns', (tester) async {
    await pump(
      tester,
      const EditionDetailScreen(editionId: WorkFixtures.editionId),
    );
    await settle(tester);

    expect(find.text('STANDARD EDITION'), findsOneWidget);
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('LANGUAGE'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('what was shown stays when the fetch lands without it', (
    tester,
  ) async {
    await pump(
      tester,
      const EditionDetailScreen(
        editionId: WorkFixtures.sparseEditionId,
        initial: Edition(
          id: WorkFixtures.sparseEditionId,
          name: 'Omnibus',
          description: 'Two volumes in one',
        ),
      ),
    );
    expect(find.text('Two volumes in one'), findsOneWidget);

    await settle(tester);
    expect(find.text('OMNIBUS EDITION'), findsOneWidget);
    expect(find.text('Two volumes in one'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('lists the collections it was opened with', (tester) async {
    final collection = SeriesCollection.fromJson(WorkFixtures.collectionJson());
    await pump(
      tester,
      EditionDetailScreen(
        editionId: WorkFixtures.sparseEditionId,
        partOf: [collection],
      ),
    );
    await settle(tester);

    expect(find.text('COLLECTIONS'), findsOneWidget);
    await tester.tap(find.byType(CollectionCard));
    await settle(tester);
    expect(find.byType(CollectionDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('nothing to say leaves the name alone, no empty card', (
    tester,
  ) async {
    await pump(
      tester,
      const EditionDetailScreen(editionId: WorkFixtures.sparseEditionId),
    );
    await settle(tester);

    expect(find.text('OMNIBUS EDITION'), findsOneWidget);
    expect(find.byType(MbCard), findsNothing);
    expect(find.text('COLLECTIONS'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('desktop body lines up under the header, no subtitle', (
    tester,
  ) async {
    DesktopLayout.debugOverride = true;
    addTearDown(() => DesktopLayout.debugOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: EditionDetailScreen(editionId: WorkFixtures.editionId),
      ),
    );
    await settle(tester);

    expect(find.text('Edition'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Standard')).dx,
      tester.getTopLeft(find.byType(DesktopIconButton)).dx,
    );
    await disposeApp(tester);
  });
}
