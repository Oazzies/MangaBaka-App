import 'package:flutter/material.dart';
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
}
