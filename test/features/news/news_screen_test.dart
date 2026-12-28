import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/news/widgets/news_series_drawer.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

/// Not in the fixture library, whose ids start at 1000.
Series _other(int i) =>
    Series.fromJson({...Fixtures.seriesJson(i), 'id': 9000 + i});

/// In the fixture library.
Series _owned(int i) => Series.fromJson(Fixtures.seriesJson(i));

News _news(
  String title, {
  NewsKind kind = NewsKind.news,
  DateTime? day,
  List<Series> series = const [],
}) => News(
  id: title,
  title: title,
  url: 'https://example.test/$title',
  author: 'Anita Tai',
  source: 'Anime News Network',
  publishedAt: (day ?? DateTime.now()).toIso8601String(),
  kind: kind,
  series: series,
);

class _Service extends Fake implements NewsService {
  List<News> articles = [];

  /// Full pages of other news before [older], when set.
  int pagesBefore = 0;
  List<News> older = [];
  bool fail = false;
  static final error = ApiException(
    message: 'Internal Server Error',
    statusCode: 500,
  );

  @override
  Future<List<News>> getCachedNews() async => const [];

  @override
  Future<List<News>> fetchNews({
    int page = 1,
    int limit = 10,
    NewsKind? kind,
  }) async {
    if (fail) throw error;
    if (page <= pagesBefore) {
      return [for (var i = 0; i < limit; i++) _news('Other $page-$i')];
    }
    if (pagesBefore > 0) return page == pagesBefore + 1 ? older : const [];
    if (page > 1) return const [];
    return [
      for (final n in articles)
        if (kind == null || n.kind == kind) n,
    ];
  }

  @override
  void dispose() {}
}

const _launcher = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late _Service service;

  /// The links opened, and whether each stayed inside the app.
  late List<(String, bool)> opened;

  setUpAll(loadAppFonts);

  setUp(() async {
    await setUpEnvironment(const Environment());
    service = _Service();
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

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(412, 915),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: NewsScreen()));
    await settle(tester);
  }

  testWidgets('shows the articles per day, with their source and author', (
    tester,
  ) async {
    final today = DateTime.now();
    service.articles = [
      _news('First', day: today),
      _news('Second', day: DateTime(today.year, today.month, today.day - 1)),
      _news('Third', day: DateTime(2025, 12, 24)),
    ];
    await open(tester);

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
      _news('First', series: [_other(1)]),
    ];
    await open(tester);

    await tester.tap(find.text('First'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened, [('https://example.test/First', true)]);

    await tester.tap(find.byType(NewsCover));
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    expect(opened, hasLength(1));
    await disposeApp(tester);
  });

  testWidgets('marks the library, and shows only its news when asked', (
    tester,
  ) async {
    service.articles = [
      _news('Mine', series: [_owned(1)]),
      _news('Other', series: [_other(2)]),
    ];
    await open(tester);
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
        _news('Mine', series: [_owned(1)]),
      ];
    await open(tester);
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
        _news('Mine', series: [_owned(1)]),
      ];
    await open(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);
    expect(find.text('No recent news about your library'), findsOneWidget);

    await tester.tap(find.text('SHOW OLDER NEWS'));
    await settle(tester);
    expect(find.text('Mine'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('labels a review among all kinds, not among reviews', (
    tester,
  ) async {
    service.articles = [_news('Plain'), _news('Praise', kind: NewsKind.review)];
    await open(tester);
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
    service.articles = [_news('Praise', kind: NewsKind.review)];
    await open(tester);
    final reviews = find.widgetWithText(MbPill, 'REVIEWS');
    expect(tester.getRect(reviews).right, greaterThan(412));

    await tester.tap(find.text('REVIEWS'));
    await settle(tester);
    expect(tester.getRect(reviews).right, lessThan(412));
    await disposeApp(tester);
  });

  testWidgets('on a phone on its side the filters scroll away', (tester) async {
    service.articles = [for (var i = 0; i < 12; i++) _news('Article $i')];
    await open(tester, size: const Size(844, 390));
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
      _news(
        'Releases',
        kind: NewsKind.releases,
        series: [for (var i = 0; i < 30; i++) _other(i), _owned(3)],
      ),
    ];
    await open(tester);
    expect(find.byType(NewsCover), findsNWidgets(4));
    expect(find.byType(UpcomingLibraryMark), findsOneWidget);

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
    expect(first.series.id, _owned(3).id);
    await disposeApp(tester);
  });

  testWidgets('a failed load says why in words, and can be retried', (
    tester,
  ) async {
    service
      ..articles = [_news('First')]
      ..fail = true;
    await open(tester);
    expect(find.text(ErrorMessages.describe(_Service.error)), findsOneWidget);
    expect(find.textContaining('Internal Server Error'), findsNothing);

    service.fail = false;
    await tester.tap(find.byType(MbSecondaryButton));
    await settle(tester);
    expect(find.text('First'), findsOneWidget);
    await disposeApp(tester);
  });
}
