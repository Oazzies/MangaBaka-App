import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/collections/widgets/work_detail_facts.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('a publisher without an id is plain text', (tester) async {
    final unlinked = WorkFixtures.collectionJson(publisher: 'Small Press')
      ..['publisher'] = {'id': null, 'name': 'Small Press'};
    final json = WorkFixtures.fullJson(media: false)
      ..['collections'] = [WorkFixtures.collectionJson(), unlinked];
    final opened = <SeriesCollection>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WorkDetailFacts(
              work: WorkDetail.fromJson(json),
              onOpenPublisher: opened.add,
              onOpenEdition: (_) {},
            ),
          ),
        ),
      ),
    );

    GestureTapCallback? tapOf(String text) => tester
        .widget<GestureDetector>(
          find
              .ancestor(
                of: find.text(text),
                matching: find.byType(GestureDetector),
              )
              .first,
        )
        .onTap;

    expect(tapOf('Panini Manga México'), isNotNull);
    expect(tapOf('Small Press'), isNull);

    await tester.tap(find.text('Panini Manga México'));
    expect(opened.single.publisherId, '246');
  });

  testWidgets('a trim size is rounded to two decimals', (tester) async {
    final json = WorkFixtures.fullJson(media: false)
      ..['trim'] = {'w_mm': 127.00000000000001, 'h_mm': 209.54999999999998};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WorkDetailFacts(
              work: WorkDetail.fromJson(json),
              onOpenPublisher: (_) {},
              onOpenEdition: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('127 × 209.55 mm'), findsOneWidget);
  });
}
