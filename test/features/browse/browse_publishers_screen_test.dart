import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/screens/browse_publishers_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_status_widgets.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_list_item.dart';

import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';

class _Publishers extends Fake implements PublisherSearchService {
  final List<Map<String, dynamic>> asked = [];

  @override
  Future<PublisherSearchResult> search(Map<String, dynamic> params) async {
    asked.add(params);
    final query = params['q'] as String?;
    if (query == 'nothing') {
      return PublisherSearchResult(publishers: [], total: 0);
    }
    if (query == 'broken') throw Exception('broken');
    return PublisherSearchResult(
      publishers: [
        for (var i = 0; i < 3; i++)
          Publisher(
            id: '$i',
            type: 'company',
            subType: 'publisher',
            aliases: const [],
            name: '${query ?? 'Publisher'} $i',
          ),
      ],
      total: 3,
    );
  }
}

class _NoRecord extends _Publishers {
  @override
  Future<Publisher> getPublisher(String id) async => throw Exception('none');
  @override
  Future<List<SimilarPublisher>> getSimilar(String id) async => const [];
  @override
  Future<PublisherStats> getStats(String id) async => throw Exception('none');
}

void main() {
  late _Publishers publishers;

  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  final field = find.byType(TextField);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pump(
    WidgetTester tester, {
    SearchBarPosition position = SearchBarPosition.top,
  }) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment());
      await SettingsManager().setBrowseSearchPosition(position);
    });
    publishers = _NoRecord();
    getIt
      ..unregister<PublisherSearchService>()
      ..registerSingleton<PublisherSearchService>(publishers);
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const BrowsePublishersScreen(),
      ),
    );
    await settle(tester);
  }

  testWidgets('lists the publishers before anything is searched', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(PublisherListItem), findsNWidgets(3));
    expect(publishers.asked.single['q'], isNull);
    expect(publishers.asked.single['sort_by'], 'series_count_desc');
  });

  testWidgets('searches while typing; back brings the whole list again', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field, 'vi');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field, 'viz');
    await settle(tester);
    expect(publishers.asked, hasLength(2));
    expect(publishers.asked.last['q'], 'viz');
    expect(find.text('viz 0'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(publishers.asked, hasLength(3));
    expect(publishers.asked.last['q'], isNull);
    expect(find.text('Publisher 0'), findsOneWidget);
    expect(find.byType(BrowsePublishersScreen), findsOneWidget);
  });

  testWidgets('says so when nothing is found or it fails', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'nothing');
    await settle(tester);
    expect(find.byType(BrowseResultsEmpty), findsOneWidget);

    await tester.enterText(field, 'broken');
    await settle(tester);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);
  });

  testWidgets('a pasted tracker link stays a search for publishers', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field, 'https://myanimelist.net/manga/2/Berserk');
    await settle(tester);
    expect(
      publishers.asked.last['q'],
      'https://myanimelist.net/manga/2/Berserk',
    );
    expect(find.byType(PublisherListItem), findsNWidgets(3));
  });

  testWidgets('sorts from the button in the field', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await settle(tester);
    await tester.tap(find.byType(ListTile).last);
    await settle(tester);
    expect(publishers.asked, hasLength(2));
    expect(publishers.asked.last['sort_by'], isNot('series_count_desc'));
  });

  testWidgets('behind its icon, leaving an unused search asks for nothing', (
    tester,
  ) async {
    await pump(tester, position: SearchBarPosition.icon);
    await tester.tap(find.byKey(const ValueKey('section_search')));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: field,
        matching: find.byIcon(Icons.arrow_back_rounded),
      ),
    );
    await settle(tester);
    expect(field, findsNothing);
    expect(publishers.asked, hasLength(1));
  });

  testWidgets('behind its icon, the order goes with the search', (
    tester,
  ) async {
    await pump(tester, position: SearchBarPosition.icon);
    await tester.tap(find.byKey(const ValueKey('section_search')));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await settle(tester);
    await tester.tap(find.byType(ListTile).last);
    await settle(tester);
    expect(publishers.asked.last['sort_by'], isNot('series_count_desc'));

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(field, findsNothing);
    expect(publishers.asked.last['sort_by'], 'series_count_desc');
  });

  testWidgets('a publisher opens without the keyboard', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'viz');
    await settle(tester);
    final focus = tester.widget<TextField>(field).focusNode!;
    expect(focus.hasFocus, isTrue);

    await tester.tap(find.text('viz 0'));
    await settle(tester);
    expect(find.byType(PublisherDetailScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(PublisherDetailScreen), findsNothing);
    expect(focus.hasFocus, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('on its side, what goes wrong fits above the keyboard', (
    tester,
  ) async {
    await pump(tester);
    turnSideways(tester, sidewaysPhones.last);
    await settle(tester);
    for (final text in ['viz', 'nothing', 'broken']) {
      await typeSideways(tester, field, text);
    }
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
  });
}
