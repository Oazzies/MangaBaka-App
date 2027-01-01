import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_filter_panel.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

import '../support/test_app.dart';

class _FakeSearchService extends Fake implements SeriesSearchService {
  final List<Map<String, dynamic>> genres;

  _FakeSearchService([this.genres = const []]);

  @override
  Future<List<Map<String, dynamic>>> getGenres() async => genres;

  @override
  Future<List<Map<String, dynamic>>> getTags() async => const [];
}

class _FakeMetadata extends Fake implements MetadataService {
  @override
  String getTagName(int id) => 'Tag $id';
}

void main() {
  late SearchFilters filters;

  setUpAll(loadAppFonts);

  Future<void> pumpPanel(
    WidgetTester tester,
    SearchFilters initial, {
    List<Map<String, dynamic>> genres = const [],
    bool showLanguages = false,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    filters = initial;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: StatefulBuilder(
              builder: (context, setState) => DesktopFilterPanel(
                filters: filters,
                onChanged: (f) => setState(() => filters = f),
                searchService: _FakeSearchService(genres),
                metadata: _FakeMetadata(),
                showLanguages: showLanguages,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the tag match switch is there before any tag is picked', (
    tester,
  ) async {
    await pumpPanel(tester, SearchFilters());

    expect(find.text('MATCH_ALL'), findsOneWidget);
    expect(find.text('MATCH_ANY'), findsOneWidget);
  });

  testWidgets('switching to match any keeps the picked tags', (tester) async {
    await pumpPanel(tester, SearchFilters(tag: const ['1', '2']));

    await tester.ensureVisible(find.text('MATCH_ANY'));
    await tester.tap(find.text('MATCH_ANY'));
    await tester.pump();

    expect(filters.tagMode, 'or');
    expect(filters.tag, ['1', '2']);

    await tester.tap(find.text('MATCH_ALL'));
    await tester.pump();
    expect(filters.tagMode, 'and');
  });

  testWidgets('a selected genre past the first row stays put when cleared', (
    tester,
  ) async {
    final genres = [
      for (var i = 0; i < 24; i++) {'value': 'g$i', 'label': 'Genre $i'},
    ];
    await pumpPanel(
      tester,
      SearchFilters(genreNot: const ['g20']),
      genres: genres,
    );
    await tester.pump(const Duration(seconds: 1));
    final chip = find.ancestor(
      of: find.text('Genre 20'),
      matching: find.byType(DesktopTriChip),
    );
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await tester.pump();
    final shown = tester.getTopLeft(chip);

    await tester.tap(chip);
    await tester.pump();

    expect(filters.genreNot, isEmpty);
    expect(chip, findsOneWidget);
    expect(tester.getTopLeft(chip), shown);
  });

  testWidgets('languages are offered only where they can be searched', (
    tester,
  ) async {
    await pumpPanel(tester, SearchFilters());
    expect(find.text('AVAILABLE_IN'), findsNothing);
    expect(find.text('ORIGINALLY_PUBLISHED_IN'), findsNothing);

    await pumpPanel(tester, SearchFilters(), showLanguages: true);
    expect(find.text('AVAILABLE_IN'), findsOneWidget);
    expect(find.text('ORIGINALLY_PUBLISHED_IN'), findsOneWidget);
  });

  testWidgets('a language chip includes, excludes and keeps its place', (
    tester,
  ) async {
    await pumpPanel(
      tester,
      SearchFilters(availableLanguageNot: const ['nl']),
      showLanguages: true,
    );
    final english = find.widgetWithText(DesktopTriChip, 'language_en');
    final dutch = find.widgetWithText(DesktopTriChip, 'language_nl');
    expect(english, findsNWidgets(2));
    expect(dutch, findsOneWidget);

    await tester.tap(english.first);
    await tester.pump();
    expect(filters.availableLanguage, ['en']);
    expect(filters.originalLanguage, isEmpty);

    final shown = tester.getTopLeft(dutch);
    await tester.tap(dutch);
    await tester.pump();
    expect(filters.availableLanguageNot, isEmpty);
    expect(tester.getTopLeft(dutch), shown);
  });

  testWidgets('show all opens the rest of one language list', (tester) async {
    await pumpPanel(tester, SearchFilters(), showLanguages: true);
    expect(find.text('language_nl'), findsNothing);

    await tester.tap(find.textContaining('SHOW_ALL').first);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('language_nl'), findsOneWidget);
  });

  testWidgets('an opened language list stays open when scrolled away', (
    tester,
  ) async {
    await pumpPanel(tester, SearchFilters(), showLanguages: true);
    await tester.tap(find.textContaining('SHOW_ALL').first);
    await tester.pump(const Duration(seconds: 1));
    tester.view.physicalSize = const Size(1000, 300);
    await tester.pump();

    final list = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    list.position.jumpTo(list.position.maxScrollExtent);
    await tester.pump();
    list.position.jumpTo(0);
    await tester.pump();

    expect(find.text('language_nl', skipOffstage: false), findsOneWidget);
  });
}
