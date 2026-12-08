import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: WorkDetailScreen(workId: id)));
    await settle(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  testWidgets('shows what the full work carries', (tester) async {
    await pump(tester, WorkFixtures.fullId);

    expect(find.text('LOS DIARIOS DE LA BOTICARIA'), findsOneWidget);
    expect(find.text('Volume 1'), findsOneWidget);
    expect(find.text('The Rumour in the Rear Palace'), findsOneWidget);
    expect(find.text('DESCRIPTION'), findsOneWidget);
    await scrollTo(tester, find.text('978-6-075-78567-7'));
    expect(find.text('Feb 7, 2024'), findsOneWidget);
    expect(find.text('176'), findsOneWidget);
    expect(find.text('12.99 USD  ·  1200 JPY'), findsOneWidget);
    expect(find.text('ISBN-13'), findsOneWidget);
    expect(find.text('127 × 180.98 mm'), findsOneWidget);
    expect(find.text('Multiple covers'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('an identifier carries a copy button', (tester) async {
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, WorkFixtures.fullId);

    final button = find.byTooltip('Copy ISBN-13');
    await scrollTo(tester, button);
    expect(
      find.descendant(of: button, matching: find.byIcon(Icons.copy_rounded)),
      findsOneWidget,
    );
    await tester.tap(find.text('978-6-075-78567-7'));
    await tester.pump();
    expect(copied, isEmpty);

    await tester.tap(button);
    await tester.pump();
    expect(copied, [
      {'text': '978-6-075-78567-7'},
    ]);
    await disposeApp(tester);
  });

  testWidgets('a sparse work shows no empty fields', (tester) async {
    await pump(tester, WorkFixtures.sparseId);

    expect(find.text('Volume 2'), findsOneWidget);
    for (final label in [
      'RELEASE DATE',
      'PAGES',
      'PRICE',
      'TRIM SIZE',
      'NOTE',
      'PUBLISHER',
      'EDITION',
      'DETAILS',
      'COLLECTIONS',
    ]) {
      expect(find.text(label), findsNothing, reason: label);
    }
    await disposeApp(tester);
  });

  testWidgets('each publisher and the edition open their pages', (
    tester,
  ) async {
    await pump(tester, WorkFixtures.fullId);

    await scrollTo(tester, find.text('SQUARE ENIX Manga'));
    await tester.tap(find.text('SQUARE ENIX Manga'));
    await settle(tester);
    final publisher = tester.widget<PublisherDetailScreen>(
      find.byType(PublisherDetailScreen),
    );
    expect(publisher.publisherId, '77');

    Navigator.of(tester.element(find.byType(PublisherDetailScreen))).pop();
    await settle(tester);
    await scrollTo(tester, find.text('Standard Edition').first);
    await tester.tap(find.text('Standard Edition').first);
    await settle(tester);
    final edition = tester.widget<EditionDetailScreen>(
      find.byType(EditionDetailScreen),
    );
    expect(edition.editionId, WorkFixtures.editionId);
    await disposeApp(tester);
  });

  testWidgets('a missing work says so without a retry', (tester) async {
    await pump(tester, 'gone');

    expect(find.text("That couldn't be found."), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await disposeApp(tester);
  });
}
