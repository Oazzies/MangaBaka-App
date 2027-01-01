import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_autocomplete_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

class _CountingSeries extends Fake implements Series {
  int reads = 0;

  @override
  String get title => 'Berserk';

  @override
  String get nativeTitle {
    reads++;
    return 'ベルセルク';
  }

  @override
  String get romanizedTitle => 'Beruseruku';

  @override
  List<String> get secondaryTitles => const ['Berserk: The Prototype'];

  @override
  String get contentRating => 'safe';
}

void main() {
  test('typing a word reads the titles of a series once', () {
    final series = _CountingSeries();
    final entries = [
      LibraryEntry(
        id: '1',
        state: 'reading',
        numberOfRereads: 0,
        series: series,
      ),
    ];

    for (final query in ['q', 'qu', 'que', 'quee', 'queen', "queen's"]) {
      final list = LibraryFilterHelper(
        allEntries: entries,
        query: query,
        contentPreferences: const [],
      ).getFilteredAndSorted();
      expect(list, isEmpty);
      expect(LibraryAutocompleteService().search(query, entries), isEmpty);
    }

    expect(series.reads, 1);
  });
}
