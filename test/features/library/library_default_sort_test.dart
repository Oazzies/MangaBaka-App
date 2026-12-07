import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/fixtures.dart';

void main() {
  LibraryEntry entry(
    int i, {
    DateTime? updatedAt,
    DateTime? createdAt,
    String state = 'reading',
  }) => LibraryEntry(
    id: 'e$i',
    state: state,
    updatedAt: updatedAt,
    createdAt: createdAt,
    series: Series.fromJson(Fixtures.seriesJson(i)),
  );

  final entries = [
    entry(1, updatedAt: DateTime.utc(2026, 1, 1)),
    entry(2),
    entry(3, updatedAt: DateTime.utc(2026, 3, 1), createdAt: DateTime(2024)),
    entry(4, updatedAt: DateTime.utc(2026, 2, 1), createdAt: DateTime(2025)),
  ];

  List<String> ids(LibraryFilterHelper helper) =>
      helper.getFilteredAndSorted().map((e) => e.id).toList();

  LibraryFilterHelper helper({SearchFilters? filters, String? defaultSortBy}) =>
      LibraryFilterHelper(
        allEntries: entries,
        query: '',
        contentPreferences: const [],
        filters: filters,
        defaultSortBy: defaultSortBy,
      );

  test('the default sort puts the most recently updated first', () {
    expect(ids(helper(defaultSortBy: 'updated_at')), ['e3', 'e4', 'e1', 'e2']);
  });

  test('a sort picked in the library overrides the default', () {
    final picked = helper(
      filters: SearchFilters(sortBy: 'created_at'),
      defaultSortBy: 'updated_at',
    );
    expect(ids(picked).take(2), ['e4', 'e3']);
  });

  test('filters without a sort still use the default', () {
    final filtered = helper(
      filters: SearchFilters(),
      defaultSortBy: 'updated_at',
    );
    expect(ids(filtered).first, 'e3');
  });

  test('an empty picked sort still uses the default', () {
    final cleared = helper(
      filters: SearchFilters(sortBy: ''),
      defaultSortBy: 'updated_at',
    );
    expect(ids(cleared).first, 'e3');
  });

  test('a frozen tab keeps its rows where they were after an edit', () {
    final order = LibraryOrderFreeze();
    List<String> tab(List<LibraryEntry> all) => LibraryFilterHelper(
      allEntries: all,
      query: '',
      contentPreferences: const [],
      defaultSortBy: 'updated_at',
    ).getByTab('reading', frozen: order).map((e) => e.id).toList();

    expect(tab(entries), ['e3', 'e4', 'e1', 'e2']);
    final edited = [...entries]..[0] = entry(1, updatedAt: DateTime.utc(2027));
    expect(tab(edited), ['e3', 'e4', 'e1', 'e2']);

    order.thaw();
    expect(tab(edited), ['e1', 'e3', 'e4', 'e2']);
  });

  test('a frozen result sorts afresh when its scope changes', () {
    final order = LibraryOrderFreeze();
    final edited = [...entries]..[0] = entry(1, updatedAt: DateTime.utc(2027));
    List<String> shown(List<LibraryEntry> all, Object scope) =>
        LibraryFilterHelper(
          allEntries: all,
          query: '',
          contentPreferences: const [],
          defaultSortBy: 'updated_at',
          frozenOrder: order,
          orderScope: scope,
        ).getFilteredAndSorted().map((e) => e.id).toList();

    expect(shown(entries, 'reading'), ['e3', 'e4', 'e1', 'e2']);
    expect(shown(edited, 'reading'), ['e3', 'e4', 'e1', 'e2']);
    expect(shown(edited, 'all'), ['e1', 'e3', 'e4', 'e2']);
  });

  test('tab counts file unknown states under reading', () {
    final counts = LibraryFilterHelper(
      allEntries: [
        entry(1),
        entry(2, state: 'completed'),
        entry(3, state: 'something_new'),
      ],
      query: '',
      contentPreferences: const [],
    ).countsByTab();
    expect(counts, {'reading': 2, 'completed': 1});
  });

  test('without a default the stored order is kept', () {
    expect(ids(helper()), ['e1', 'e2', 'e3', 'e4']);
  });

  test('only library sorts offer recently updated', () {
    final l10n = LocalizationService();
    expect(searchSortOptions(l10n, library: true).keys.first, 'updated_at');
    expect(searchSortOptions(l10n).containsKey('updated_at'), isFalse);
  });
}
