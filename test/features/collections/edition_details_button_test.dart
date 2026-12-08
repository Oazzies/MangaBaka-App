import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/widgets/collections_browse_rows.dart';
import 'package:mangabaka_app/features/collections/widgets/edition_details_button.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_metadata_panels.dart';

import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  const edition = Edition(id: 'e1', name: 'Omnibus Edition');

  final rows = <String, Widget Function(VoidCallback)>{
    'collections browse': (onTap) =>
        CollectionsEditionRow(edition: edition, selected: false, onTap: onTap),
    'publisher': (onTap) =>
        PublisherEditionTile(edition: edition, selected: false, onTap: onTap),
  };

  for (final MapEntry(key: name, value: build) in rows.entries) {
    testWidgets('$name row: tap filters, the info button opens the edition', (
      tester,
    ) async {
      var filtered = 0;
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: build(() => filtered++))),
      );

      await tester.tap(find.text('OMNIBUS EDITION'));
      await tester.pump();
      expect(filtered, 1);
      expect(find.byType(EditionDetailScreen), findsNothing);

      await tester.tap(find.byIcon(EditionDetailsButton.icon));
      await settle(tester);
      expect(filtered, 1);
      final screen = tester.widget<EditionDetailScreen>(
        find.byType(EditionDetailScreen),
      );
      expect(screen.editionId, 'e1');
      await disposeApp(tester);
    });

    testWidgets('$name row: desktop draws the desktop button', (tester) async {
      DesktopLayout.debugOverride = true;
      addTearDown(() => DesktopLayout.debugOverride = null);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: build(() {}))));

      expect(
        find.ancestor(
          of: find.byIcon(EditionDetailsButton.icon),
          matching: find.byType(DesktopIconButton),
        ),
        findsOneWidget,
      );
      expect(find.byType(IconButton), findsNothing);
    });
  }

  testWidgets('an edition without an id has no info button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CollectionsEditionRow(
            edition: const Edition(id: '', name: 'Unknown'),
            selected: false,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.byIcon(EditionDetailsButton.icon), findsNothing);
  });
}
