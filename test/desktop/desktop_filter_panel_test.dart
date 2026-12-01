import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_filter_panel.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

import '../responsive/support/test_app.dart';

class _FakeSearchService extends Fake implements SeriesSearchService {
  @override
  Future<List<Map<String, dynamic>>> getGenres() async => const [];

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

  Future<void> pumpPanel(WidgetTester tester, SearchFilters initial) async {
    tester.view.physicalSize = const Size(1000, 1600);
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
                searchService: _FakeSearchService(),
                metadata: _FakeMetadata(),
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
}
