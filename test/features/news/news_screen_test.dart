import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/news/widgets/news_card.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/news/widgets/news_series_drawer.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/news_screen_fakes.dart';
import '../../support/test_app.dart';

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late FakeNewsPages service;

  /// The links opened, and whether each stayed inside the app.
  late List<(String, bool)> opened;

  setUpAll(loadAppFonts);

  setUp(() async {
    await setUpEnvironment(const Environment());
    service = FakeNewsPages();
    getIt.unregister<NewsService>();
    getIt.registerSingleton<NewsService>(service);
    opened = [];
    messenger.setMockMethodCallHandler(_launcher, (call) async {
      final link = call.arguments as Map<Object?, Object?>;
      opened.add((link['url']! as String, link['useWebView']! as bool));
      return true;
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(_launcher, null);
    await tearDownEnvironment();
  });

  testWidgets('shows the articles per day, with their source and author', (
    tester,
  ) async {
    final today = DateTime.now();
    service.articles = [
      screenNews('First', day: today),
      screenNews(
        'Second',
        day: DateTime(today.year, today.month, today.day - 1),
      ),
      screenNews('Third', day: DateTime(2025, 12, 24)),
    ];
    await openNews(tester);

    expect(find.text('First'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
    expect(find.text('WEDNESDAY 24 DECEMBER 2025'), findsOneWidget);
    expect(find.text('Anime News Network · Anita Tai'), findsNWidgets(3));
    await disposeApp(tester);
  });

  testWidgets('an article opens on top of the app, a cover its series', (
    tester,
  ) async {
    service.articles = [
      screenNews('First', series: [otherSeries(1)]),
    ];
    await openNews(tester);

    await tester.tap(find.text('First'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened, [('https://example.test/First', true)]);

    await tester.tap(find.byType(NewsCover));
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    expect(opened, hasLength(1));
    await disposeApp(tester);
  });

  testWidgets('days scrolled past are not kept', (tester) async {
    service.articles = [
      for (var i = 0; i < 30; i++)
        screenNews(
          'List $i',
          kind: NewsKind.releases,
          day: DateTime(2025, 12, 30 - i),
          series: [for (var s = 0; s < 8; s++) otherSeries(s)],
        ),
    ];
    await openNews(tester);
    await tester.scrollUntilVisible(
      find.text('List 29'),
      600,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.vertical,
      ),
    );
    await settle(tester);

    final built = find.byType(NewsCard, skipOffstage: false).evaluate().length;
    expect(built, lessThan(12));
    await disposeApp(tester);
  });

  testWidgets('labels a review among all kinds, not among reviews', (
    tester,
  ) async {
    service.articles = [
      screenNews('Plain'),
      screenNews('Praise', kind: NewsKind.review),
    ];
    await openNews(tester);
    expect(find.text('REVIEW'), findsOneWidget);

    await tester.tap(find.text('REVIEWS'));
    await settle(tester);
    expect(find.text('Praise'), findsOneWidget);
    expect(find.text('Plain'), findsNothing);
    expect(find.text('REVIEW'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a filter cut off by the edge comes into view when picked', (
    tester,
  ) async {
    service.articles = [screenNews('Praise', kind: NewsKind.review)];
    await openNews(tester);
    final reviews = find.widgetWithText(MbPill, 'REVIEWS');
    expect(tester.getRect(reviews).right, greaterThan(412));

    await tester.tap(find.text('REVIEWS'));
    await settle(tester);
    expect(tester.getRect(reviews).right, lessThan(412));
    await disposeApp(tester);
  });

  testWidgets('on a phone on its side the filters scroll away', (tester) async {
    service.articles = [for (var i = 0; i < 12; i++) screenNews('Article $i')];
    await openNews(tester, size: const Size(844, 390));
    expect(find.text('FROM LIBRARY').hitTestable(), findsOneWidget);

    await tester.drag(find.text('Article 1'), const Offset(0, -250));
    await settle(tester);
    expect(find.text('FROM LIBRARY').hitTestable(), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a long release list opens in full, the library first', (
    tester,
  ) async {
    service.articles = [
      screenNews(
        'Releases',
        kind: NewsKind.releases,
        series: [for (var i = 0; i < 30; i++) otherSeries(i), ownedSeries(3)],
      ),
    ];
    await openNews(tester);
    expect(find.byType(NewsCover), findsNWidgets(4));
    expect(find.byType(UpcomingLibraryMark), findsOneWidget);

    expect(find.bySemanticsLabel('31 series'), findsOneWidget);
    await tester.tap(find.text('+27'));
    await settle(tester);
    expect(find.text('31 SERIES'), findsOneWidget);
    expect(opened, isEmpty);

    final first = tester.widget<NewsCover>(
      find
          .descendant(
            of: find.byType(NewsSeriesDrawer),
            matching: find.byType(NewsCover),
          )
          .first,
    );
    expect(first.series.id, ownedSeries(3).id);
    await disposeApp(tester);
  });

  testWidgets('a failed load says why in words, and can be retried', (
    tester,
  ) async {
    service
      ..articles = [screenNews('First')]
      ..fail = true;
    await openNews(tester);
    expect(
      find.text(ErrorMessages.describe(FakeNewsPages.error)),
      findsOneWidget,
    );
    expect(find.textContaining('Internal Server Error'), findsNothing);

    service.fail = false;
    await tester.tap(find.byType(MbSecondaryButton));
    await settle(tester);
    expect(find.text('First'), findsOneWidget);
    await disposeApp(tester);
  });
}
