import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chip_badge.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_sort.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  LibraryEntry entry(
    String title,
    int priority, {
    String state = 'plan_to_read',
    int day = 1,
  }) => LibraryEntry(
    id: title,
    state: state,
    priority: priority,
    updatedAt: DateTime.utc(2027, 1, day),
    series: Series.fromJson({'id': title, 'title': title}),
  );

  List<String> sorted(List<LibraryEntry> entries, String sortBy) {
    final copy = [...entries];
    LibrarySort.apply(copy, sortBy);
    return [for (final e in copy) e.id];
  }

  final planned = [
    entry('b', 20, day: 9),
    entry('low', 10),
    entry('a', 25),
    entry('high', 30),
  ];

  test('planned series sort by level, and by title within one', () {
    expect(sorted(planned, 'priority_desc'), ['high', 'a', 'b', 'low']);
    expect(sorted(planned, 'priority_asc'), ['low', 'a', 'b', 'high']);
  });

  test('the others follow, the last updated first, whatever they hold', () {
    final mixed = [
      entry('old', 30, state: 'reading', day: 2),
      ...planned,
      entry('new', 10, state: 'completed', day: 5),
    ];
    expect(sorted(mixed, 'priority_desc'), [
      ...['high', 'a', 'b', 'low'],
      ...['new', 'old'],
    ]);
    expect(sorted(mixed, 'priority_asc'), [
      ...['low', 'a', 'b', 'high'],
      ...['new', 'old'],
    ]);
  });

  test('only the library offers it', () {
    final l10n = LocalizationService();
    const keys = ['priority_desc', 'priority_asc'];
    expect(searchSortOptions(l10n, library: true).keys, containsAll(keys));
    expect(searchSortOptions(l10n).keys.where(keys.contains), isEmpty);
  });

  test('its chip in the library shows the name of the sort', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final l10n = LocalizationService();
    await l10n.init();
    expect(filterSortLabel('priority_desc', l10n), 'Priority (High to Low)');
    expect(filterSortLabel('priority_asc', l10n), 'Priority (Low to High)');
  });
}
