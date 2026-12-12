import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

class _Pending extends Fake implements CollectionService {
  final works = <Completer<WorkDetail>>[];
  final editions = <Completer<Edition>>[];

  @override
  Future<WorkDetail> fetchWork(String id) {
    works.add(Completer());
    return works.last.future;
  }

  @override
  Future<Edition> fetchEdition(String id) {
    editions.add(Completer());
    return editions.last.future;
  }
}

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  final failure = ApiException(message: 'down', statusCode: 503);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pump();
  }

  testWidgets('work retry shows loading and asks once', (tester) async {
    final service = _Pending();
    await pump(tester, WorkDetailScreen(workId: 'w', service: service));

    service.works.single.completeError(failure);
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(MbSpinner), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(service.works, hasLength(2));

    service.works.last.complete(WorkDetail.fromJson(WorkFixtures.sparseJson()));
    await tester.pump();
    expect(find.text('Volume 2'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('edition retry shows loading and asks once', (tester) async {
    final service = _Pending();
    await pump(tester, EditionDetailScreen(editionId: 'e', service: service));

    service.editions.single.completeError(failure);
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(MbSpinner), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(service.editions, hasLength(2));

    service.editions.last.complete(
      Edition.fromJson(WorkFixtures.editionJson()),
    );
    await tester.pump();
    expect(find.text('Standard'), findsOneWidget);
    await disposeApp(tester);
  });
}
