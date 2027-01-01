import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chip_badge.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';

class _FakeMetadataService extends Fake implements MetadataService {
  @override
  String getGenreLabel(String value) => value;
  @override
  String getTagName(int id) => 'Tag $id';
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Column(children: [child])),
);

void main() {
  test('a recently updated sort chip shows its name, not its key', () {
    final l10n = LocalizationService();
    expect(
      filterSortLabel('updated_at', l10n),
      l10n.translate('recently_updated_sort'),
    );
  });

  testWidgets('the strip keeps its height with and without chips', (
    tester,
  ) async {
    var filters = SearchFilters();
    late StateSetter rebuild;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return FilterChipsRow(
              filters: filters,
              onFiltersChanged: (f) => setState(() => filters = f),
              metadata: _FakeMetadataService(),
            );
          },
        ),
      ),
    );

    final empty = tester.getSize(find.byType(FilterChipsRow));
    expect(empty.height, FilterChipsRow.stripHeight);
    expect(find.byType(FilterChipBadge), findsNothing);

    rebuild(() => filters = SearchFilters(genre: const ['action', 'drama']));
    await tester.pump();

    expect(find.byType(FilterChipBadge), findsNWidgets(2));
    expect(tester.getSize(find.byType(FilterChipsRow)), empty);

    await tester.tap(find.byIcon(Icons.restart_alt_rounded));
    await tester.pump();
    expect(filters.isEmpty, isTrue);
  });

  testWidgets('matching any tag shows a chip that resets it', (tester) async {
    var filters = SearchFilters(tag: const ['1', '2'], tagMode: 'or');
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => FilterChipsRow(
            filters: filters,
            onFiltersChanged: (f) => setState(() => filters = f),
            metadata: _FakeMetadataService(),
          ),
        ),
      ),
    );

    expect(find.byType(FilterChipBadge), findsNWidgets(3));
    expect(find.textContaining('TAGS: MATCH_ANY'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(RawChip, 'TAGS: MATCH_ANY'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pump();
    expect(filters.tagMode, 'and');
    expect(filters.tag, ['1', '2']);
  });

  testWidgets('each language chip names its filter and clears only itself', (
    tester,
  ) async {
    var filters = SearchFilters(
      originalLanguageNot: const ['ja'],
      availableLanguage: const ['en', 'ja'],
    );
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => FilterChipsRow(
            filters: filters,
            onFiltersChanged: (f) => setState(() => filters = f),
            metadata: _FakeMetadataService(),
          ),
        ),
      ),
    );

    expect(find.text('AVAILABLE_IN: LANGUAGE_EN'), findsOneWidget);
    expect(find.text('AVAILABLE_IN: LANGUAGE_JA'), findsOneWidget);
    expect(
      find.text('- ORIGINALLY_PUBLISHED_IN: LANGUAGE_JA'),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(RawChip, 'AVAILABLE_IN: LANGUAGE_EN'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pump();

    expect(filters.availableLanguage, ['ja']);
    expect(filters.originalLanguageNot, ['ja']);
  });

  testWidgets('a query relabels the sort chip without remounting it', (
    tester,
  ) async {
    var filters = SearchFilters(sortBy: 'score_desc', genre: ['action']);
    Widget row({required bool relevanceOnly}) => _host(
      FilterChipsRow(
        filters: filters,
        onFiltersChanged: (f) => filters = f,
        metadata: _FakeMetadataService(),
        relevanceOnly: relevanceOnly,
      ),
    );
    final sortChip = find.byKey(const ValueKey('sort'));
    Finder deleteOn(Finder chip) =>
        find.descendant(of: chip, matching: find.byIcon(Icons.close_rounded));

    await tester.pumpWidget(row(relevanceOnly: false));
    final mounted = tester.element(sortChip);
    expect(find.text('RATING_DESC'), findsOneWidget);

    await tester.pumpWidget(row(relevanceOnly: true));
    await tester.pumpAndSettle();
    expect(tester.element(sortChip), same(mounted));
    expect(find.text('RELEVANCE_SORT'), findsOneWidget);
    expect(deleteOn(sortChip), findsNothing);
    await tester.tap(sortChip);
    expect(filters.sortBy, 'score_desc');

    await tester.pumpWidget(row(relevanceOnly: false));
    await tester.pumpAndSettle();
    expect(tester.element(sortChip), same(mounted));
    expect(find.text('RATING_DESC'), findsOneWidget);
    expect(deleteOn(sortChip), findsOneWidget);
  });

  testWidgets('chips fade out at an edge with more behind it', (tester) async {
    Future<List<int>> edges() async {
      final image = await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('strip')),
        );
        final image = await boundary.toImage();
        return (image, (await image.toByteData())!);
      });
      final (picture, bytes) = image!;
      int alpha(int x) => bytes.getUint8(
        (FilterChipsRow.stripHeight ~/ 2 * picture.width + x) * 4 + 3,
      );
      final all = [alpha(1), alpha(picture.width ~/ 2), alpha(picture.width - 2)];
      picture.dispose();
      return all;
    }

    Widget strip(List<String> genres) => MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          child: RepaintBoundary(
            key: const ValueKey('strip'),
            child: Material(
              type: MaterialType.transparency,
              child: FilterChipsRow(
                filters: SearchFilters(genre: genres),
                onFiltersChanged: (_) {},
                metadata: _FakeMetadataService(),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(strip([for (var i = 0; i < 12; i++) 'genre $i']));
    await tester.pumpAndSettle();
    final start = await edges();
    expect(start.first, greaterThan(200));
    expect(start.last, lessThan(40));

    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    final end = await edges();
    expect(end.first, lessThan(40));
    expect(end.last, greaterThan(20));
  });
}
