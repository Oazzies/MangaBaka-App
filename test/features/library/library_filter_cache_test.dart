import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_filter_cache.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/fixtures.dart';

void main() {
  LibraryEntry entry(int i) => LibraryEntry(
    id: 'e$i',
    state: 'reading',
    series: Series.fromJson(Fixtures.seriesJson(i)),
  );

  final filters = SearchFilters();
  final rows = [entry(1), entry(2)];
  late LibraryFilterCache cache;
  late LibraryOrderFreeze order;

  setUp(() {
    cache = LibraryFilterCache();
    order = LibraryOrderFreeze();
  });

  tearDown(() => order.dispose());

  LibraryFilterHelper helper(List<LibraryEntry> entries, {String query = ''}) =>
      cache.helperFor(
        entries: entries,
        query: query,
        filters: filters,
        contentPreferences: const [],
        defaultSortBy: null,
        frozenOrder: order,
        orderScope: (null, 'all'),
      );

  test('a rebuilt list holding the same rows reuses the result', () {
    final first = helper(rows);
    expect(identical(helper([...rows]), first), isTrue);
  });

  test('a changed row, query or thawed order filters afresh', () {
    final first = helper(rows);
    expect(identical(helper([rows.first, entry(2)]), first), isFalse);

    final second = helper(rows);
    expect(identical(helper(rows, query: 'x'), second), isFalse);

    final third = helper(rows);
    third.getFilteredAndSorted();
    order.thaw();
    expect(identical(helper(rows), third), isFalse);
  });
}
