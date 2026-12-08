import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';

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
    expect(find.text('English (English)'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('renders the edition it was opened with at once', (tester) async {
    await pump(
      tester,
      const EditionDetailScreen(
        editionId: 'e1',
        initial: Edition(id: 'e1', name: 'Omnibus Edition'),
      ),
    );

    expect(find.text('OMNIBUS EDITION'), findsOneWidget);
    expect(find.text('DESCRIPTION'), findsNothing);
    await disposeApp(tester);
  });
}
