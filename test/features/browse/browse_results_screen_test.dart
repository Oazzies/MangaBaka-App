import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_body.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_status_widgets.dart';
import 'package:mangabaka_app/features/browse/widgets/results/shuffle_button.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';

import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';

class MockSeriesSearchService extends Fake implements SeriesSearchService {
  List<Series> response = [];
  final List<String> queries = [];
  bool wasCalled = false;
  bool shouldFail = false;

  @override
  Future<SeriesSearchResult> searchSeries(String query, {String? sortBy, String? type, Map<String, dynamic>? extraParams}) async {
    wasCalled = true;
    queries.add(query);
    if (shouldFail) throw Exception('Search failed');
    final page = extraParams?['page'] ?? 1;
    // Later pages get their own ids, as the API's would; repeats end the list.
    final series = page == 1
        ? response
        : [
            for (final s in response)
              Series.fromJson({'id': '$page-${s.id}', 'title': s.title}),
          ];
    return SeriesSearchResult(series: series, total: response.length);
  }

  @override
  Future<List<Series>> searchSeriesByName(String query, {String? sortBy, String? type, Map<String, dynamic>? extraParams}) async {
    wasCalled = true;
    if (shouldFail) throw Exception('Search failed');
    return response;
  }
}

class MockProfileAuthService extends Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => false;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

class MockSeriesService extends Fake implements SeriesService {
  @override
  Future<Series> fetchSeries(String id) async => Series.fromJson({'id': id, 'title': 'Mock'});
}

class MockPublisherSearchService extends Fake implements PublisherSearchService {
  @override
  Future<PublisherSearchResult> search(Map<String, dynamic> params) async {
    return PublisherSearchResult(publishers: [], total: 0);
  }
}

class MockLibraryService extends Fake implements LibraryService {
  @override
  Stream<LibraryEntry?> watchEntryFromDb(String id) => Stream.value(null);
}

void main() {
  late MockSeriesSearchService mockSearchService;
  // The search field scrolls too.
  final results = find.descendant(
    of: find.byType(BrowseResultsBody),
    matching: find.byType(Scrollable),
  );

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return '.';
      },
    );
    SharedPreferences.setMockInitialValues({});
    await resetServiceLocator();
    await SettingsManager().init();
    
    getIt.registerSingleton<LoggingService>(LoggingService());
    mockSearchService = MockSeriesSearchService();
    getIt.registerSingleton<SeriesSearchService>(mockSearchService);
    getIt.registerSingleton<ProfileAuthService>(MockProfileAuthService());
    getIt.registerSingleton<SeriesService>(MockSeriesService());
    getIt.registerSingleton<PublisherSearchService>(MockPublisherSearchService());
    getIt.registerSingleton<LibraryService>(MockLibraryService());
    getIt.registerSingleton<MetadataService>(MetadataService());
  });

  Widget createWidgetUnderTest() {
    return const MaterialApp(
      home: BrowseResultsScreen(sortType: 'Test Search', sortBy: 'test'),
    );
  }

  testWidgets('BrowseResultsScreen renders title and results', (WidgetTester tester) async {
    mockSearchService.response = [
      Series.fromJson({'id': '1', 'title': 'Result 1'}),
    ];

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('TEST SEARCH'), findsOneWidget);
    expect(find.text('Result 1'), findsAtLeast(1));
  });

  testWidgets('BrowseResultsScreen shows loading state initially', (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    expect(find.byType(BrowseResultsLoading), findsOneWidget);
    await tester.pumpAndSettle(); // Resolve pending timers from initState fetch
  });

  testWidgets('BrowseResultsScreen shows empty state when no results found', (WidgetTester tester) async {
    mockSearchService.response = [];

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.byType(BrowseResultsEmpty), findsOneWidget);
  });

  testWidgets('BrowseResultsScreen shows error state and allows retry', (WidgetTester tester) async {
    mockSearchService.shouldFail = true;

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.byType(BrowseResultsError), findsOneWidget);
    
    mockSearchService.shouldFail = false;
    mockSearchService.response = [Series.fromJson({'id': '1', 'title': 'Result 1'})];
    
    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();

    expect(mockSearchService.wasCalled, isTrue);
    expect(find.text('Result 1'), findsAtLeast(1));
  });

  testWidgets('BrowseResultsScreen triggers pagination on scroll', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());

    mockSearchService.response = List.generate(20, (i) => Series.fromJson({
      'id': '$i',
      'title': 'Result $i',
    }));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    mockSearchService.wasCalled = false;
    
    final scrollableFinder = results;
    await tester.runAsync(() async {
      await tester.fling(scrollableFinder, const Offset(0, -1000), 1000);
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    
    expect(mockSearchService.wasCalled, isTrue);
  });

  testWidgets('BrowseResultsScreen shows back to top button after scrolling', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());

    mockSearchService.response = List.generate(20, (i) => Series.fromJson({
      'id': '$i',
      'title': 'Result $i',
    }));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);

    final scrollableFinder = results;
    await tester.runAsync(() async {
      await tester.fling(scrollableFinder, const Offset(0, -1000), 1000);
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    
    await tester.runAsync(() async {
      await tester.tap(find.byType(FloatingActionButton));
    });
    await tester.pumpAndSettle();
    
    final ScrollableState scrollable = tester.state(results);
    expect(scrollable.position.pixels, 0.0);
  });

  for (final (name, publisher, ownSource) in [
    ('offer everything', null, false),
    ('leave out the publisher of its own list', 'Viz', false),
    ('leave out the languages for a source of its own', null, true),
  ]) {
    testWidgets('the filters $name', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.reset());

      await tester.pumpWidget(MaterialApp(
        home: BrowseResultsScreen(sortType: 'Test Search', sortBy: 'test', publisher: publisher, source: ownSource ? mockSearchService.searchSeries : null),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.filter_list_rounded));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_RATING'), findsOneWidget);
      expect(find.text('FILTER_PUBLISHER'), publisher == null ? findsOneWidget : findsNothing);
      expect(find.text('AVAILABLE_IN'), ownSource ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('the search button on the right opens a search of the section', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    await SettingsManager().setBrowseSearchPosition(SearchBarPosition.icon);
    addTearDown(() => SettingsManager().setBrowseSearchPosition(SearchBarPosition.top));
    mockSearchService.response = [Series.fromJson({'id': '1', 'title': 'Result 1'})];

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('section_search'));
    expect(tester.getCenter(button).dx, greaterThan(300));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField)).width, greaterThan(300));
    expect(find.byIcon(Icons.filter_list_rounded), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'isekai');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(mockSearchService.queries, ['', 'isekai']);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BrowseResultsScreen), findsOneWidget);
    expect(find.text('TEST SEARCH'), findsOneWidget);
    expect(mockSearchService.queries.last, '');
  });

  testWidgets('Random can be shuffled again, other sections cannot', (WidgetTester tester) async {
    mockSearchService.response = [Series.fromJson({'id': '1', 'title': 'Result 1'})];
    await tester.pumpWidget(const MaterialApp(
      home: BrowseResultsScreen(sortType: 'Random', sortBy: 'random', subtitle: 'Manhwa'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Manhwa'), findsOneWidget);
    expect(mockSearchService.queries, hasLength(1));

    await tester.tap(find.byType(ShuffleButton));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Result 1'), findsOneWidget, reason: 'the old list stays until the new one is in');
    await tester.pumpAndSettle();
    expect(mockSearchService.queries, hasLength(2));
    final count = find.byIcon(Icons.article_outlined);
    expect(count, findsNothing, reason: 'it differs for every shuffle');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();
    expect(find.byType(ShuffleButton), findsNothing);
    expect(count, findsOneWidget);
  });
}
