import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import 'series_detail_harness.dart';

void main() {
  late MockSeriesService mockSeriesService;
  late MockLibraryService mockLibraryService;
  late MockProfileAuthService mockAuthService;
  AppDatabase? db;

  final testSeries = Series.fromJson({
    'id': '123',
    'title': 'Test Manga',
    'native_title': 'Native',
    'description': 'Description',
  });

  setUp(() async {
    final fakes = await registerSeriesDetailFakes();
    mockSeriesService = fakes.series;
    mockLibraryService = fakes.library;
    mockAuthService = fakes.auth;
    db = fakes.db;
  });

  tearDown(() async {
    await db?.close();
  });

  Widget createWidgetUnderTest() {
    return MaterialApp(
      home: SeriesDetailScreen(series: testSeries),
    );
  }

  testWidgets('SeriesDetailScreen renders fetched info on success', (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    expect(find.text('Fetched Title'), findsAtLeast(1));
  });

  testWidgets('SeriesDetailScreen shows error banner on fetch failure', (WidgetTester tester) async {
    mockSeriesService.error = Exception('Network error');
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    expect(find.text('error_generic'), findsOneWidget);
    
    mockSeriesService.error = null;
    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();
    expect(mockSeriesService.refreshCalls, 1);
    expect(find.text('error_generic'), findsNothing);
  });

  testWidgets('a missing series offers no retry', (tester) async {
    mockSeriesService.error = ApiException(
      message: 'Series not found',
      statusCode: 404,
      code: 'NOT_FOUND',
    );
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('error_not_found'), findsOneWidget);
    expect(find.text('retry'), findsNothing);
  });

  testWidgets('a filtered series says why and offers no retry', (tester) async {
    mockSeriesService.error = ApiException(
      message: 'filtered',
      statusCode: 403,
      code: 'CONTENT_FILTERED',
    );
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('error_content_filtered'), findsOneWidget);
    expect(find.text('retry'), findsNothing);
  });

  testWidgets('SeriesDetailScreen allows adding to library when logged in (wide: sidebar button, no FAB)', (WidgetTester tester) async {
    mockAuthService.isLoggedIn = true;
    
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    await tester.pump();
    addTearDown(() => tester.view.reset());
    
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    
    final fabFinder = find.byKey(const Key('add_to_library_button'));
    expect(find.byKey(const Key('add_to_library_fab')), findsNothing);
    expect(fabFinder, findsOneWidget);
    
    await tester.tap(fabFinder);
    await tester.pump();
    await tester.pumpAndSettle();
    
    expect(mockLibraryService.createCalled, isTrue);
  });

  testWidgets('SeriesDetailScreen allows adding to library when logged in (phone: FAB)', (WidgetTester tester) async {
    mockAuthService.isLoggedIn = true;
    
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1.0;
    await tester.pump();
    addTearDown(() => tester.view.reset());
    
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    
    final fabFinder = find.byKey(const Key('add_to_library_fab'));
    expect(fabFinder, findsOneWidget);
    expect(tester.widget<FloatingActionButton>(fabFinder).onPressed, isNotNull);
    
    await tester.tap(fabFinder);
    await tester.pump();
    await tester.pumpAndSettle();
    
    expect(mockLibraryService.createCalled, isTrue);
  });

  testWidgets('SeriesDetailScreen fetches tab data when switching tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    
    final coverTabFinder = find.text(
      LocalizationService().translate('tab_covers').toUpperCase(),
    );
    await tester.ensureVisible(coverTabFinder);
    await tester.pumpAndSettle();

    await tester.tap(coverTabFinder);
    await tester.pumpAndSettle();
    expect(mockSeriesService.fetchCoversCalled, isTrue);
  });

  testWidgets('a failed tab offers its own retry and leaves the page banner off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    mockSeriesService.coversError = Exception('covers down');

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    final coverTab = find.text(
      LocalizationService().translate('tab_covers').toUpperCase(),
    );
    await tester.ensureVisible(coverTab);
    await tester.pumpAndSettle();
    await tester.tap(coverTab);
    await tester.pumpAndSettle();

    expect(find.text('error_generic'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    expect(mockSeriesService.coverCalls, 1);

    mockSeriesService.coversError = null;
    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();

    expect(mockSeriesService.coverCalls, 2);
    expect(find.text('error_generic'), findsNothing);
  });
}
