import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

LibraryEntry _entry(
  String id, {
  String contentRating = 'safe',
  String hasAnime = 'false',
  List<String> publishers = const [],
}) {
  final series = Series(
    id: id,
    title: 'Series $id',
    state: 'reading',
    nativeTitle: '',
    romanizedTitle: '',
    secondaryTitles: const [],
    coverUrl: '',
    rawCoverUrl: '',
    authors: const [],
    artists: const [],
    description: '',
    year: '',
    status: 'ongoing',
    isLicensed: 'false',
    hasAnime: hasAnime,
    contentRating: contentRating,
    type: 'manga',
    rating: '',
    finalVolume: '',
    totalChapters: '',
    links: const [],
    publishers: publishers,
    genres: const [],
    tags: const [],
    lastUpdated: '',
  );
  return LibraryEntry(id: id, state: 'reading', series: series);
}

List<String> _ids(List<LibraryEntry> entries, SearchFilters filters) {
  return LibraryFilterHelper(
    allEntries: entries,
    query: '',
    contentPreferences: const [],
    filters: filters,
  ).getFilteredAndSorted().map((e) => e.series.id).toList();
}

void main() {
  group('LibraryFilterHelper publisher filter', () {
    final entries = [
      _entry('viz', publishers: ['VIZ Media']),
      _entry('kodansha', publishers: ['Kodansha']),
      _entry('none'),
    ];

    test('keeps series whose publisher contains the name, ignoring case', () {
      expect(_ids(entries, SearchFilters(publisher: ['viz'])), ['viz']);
    });

    test('keeps series matching any of several names', () {
      expect(_ids(entries, SearchFilters(publisher: ['viz', 'KODANSHA'])), [
        'viz',
        'kodansha',
      ]);
    });
  });

  group('LibraryFilterHelper content rating filter', () {
    final entries = [
      _entry('safe'),
      _entry('suggestive', contentRating: 'suggestive'),
      _entry('erotica', contentRating: 'erotica'),
    ];

    test('keeps only included ratings', () {
      expect(
        _ids(entries, SearchFilters(contentRating: ['safe', 'suggestive'])),
        ['safe', 'suggestive'],
      );
    });

    test('drops excluded ratings', () {
      expect(_ids(entries, SearchFilters(contentRatingNot: ['erotica'])), [
        'safe',
        'suggestive',
      ]);
    });
  });

  group('LibraryFilterHelper has anime filter', () {
    final entries = [
      _entry('anime', hasAnime: 'true'),
      _entry('no-anime'),
      _entry('unknown', hasAnime: ''),
    ];

    test('yes keeps only series with an adaptation', () {
      expect(_ids(entries, SearchFilters(hasAnime: true)), ['anime']);
    });

    test('no keeps series without a known adaptation', () {
      expect(_ids(entries, SearchFilters(hasAnime: false)), [
        'no-anime',
        'unknown',
      ]);
    });
  });
}
