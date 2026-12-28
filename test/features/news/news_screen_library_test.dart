import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';

import '../../support/news_screen_fakes.dart';
import '../../support/test_app.dart';

void main() {
  late FakeNewsPages service;

  setUpAll(loadAppFonts);

  setUp(() async {
    await setUpEnvironment(const Environment());
    service = FakeNewsPages();
    getIt.unregister<NewsService>();
    getIt.registerSingleton<NewsService>(service);
  });

  tearDown(tearDownEnvironment);

  testWidgets('marks the library, and shows only its news when asked', (
    tester,
  ) async {
    service.articles = [
      screenNews('Mine', series: [ownedSeries(1)]),
      screenNews('Other', series: [otherSeries(2)]),
    ];
    await openNews(tester);
    expect(find.byType(UpcomingLibraryMark), findsOneWidget);

    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);
    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Other'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('goes back in time for the library until it finds something', (
    tester,
  ) async {
    service
      ..pagesBefore = 3
      ..older = [
        screenNews('Mine', series: [ownedSeries(1)]),
      ];
    await openNews(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);

    expect(find.text('Mine'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('pauses the search for library news, and goes on when asked', (
    tester,
  ) async {
    service
      ..pagesBefore = 7
      ..older = [
        screenNews('Mine', series: [ownedSeries(1)]),
      ];
    await openNews(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);
    expect(find.text('No recent news about your library'), findsOneWidget);

    await tester.tap(find.text('SHOW OLDER NEWS'));
    await settle(tester);
    expect(find.text('Mine'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('scrolling does not wake the paused search', (tester) async {
    service
      ..articles = [
        for (var i = 0; i < 10; i++)
          screenNews('Mine $i', series: [ownedSeries(1)]),
      ]
      ..pagesBefore = 50;
    await openNews(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);
    final list = find.byType(CustomScrollView);
    await tester.drag(list, const Offset(0, -2000));
    await settle(tester);
    expect(find.text('SHOW OLDER NEWS'), findsOneWidget);

    final before = service.requests;
    await tester.drag(list, const Offset(0, 60));
    await settle(tester);
    await tester.drag(list, const Offset(0, -60));
    await settle(tester);
    expect(service.requests, before);
    expect(find.text('SHOW OLDER NEWS'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a search that fails does not claim there is no news', (
    tester,
  ) async {
    service.pagesBefore = 1;
    await openNews(tester);
    service.fail = true;
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);

    expect(find.text('No recent news about your library'), findsNothing);
    expect(
      find.text(ErrorMessages.describe(FakeNewsPages.error)),
      findsOneWidget,
    );
    await disposeApp(tester);
  });
}
