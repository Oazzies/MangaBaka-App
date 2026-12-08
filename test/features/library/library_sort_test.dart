import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_sort.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

LibraryEntry _entry(String id, {String? startDate, String? endDate}) {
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
    published: {'start_date': startDate, 'end_date': endDate},
    status: 'ongoing',
    isLicensed: 'false',
    hasAnime: 'false',
    contentRating: 'safe',
    type: 'manga',
    rating: '',
    finalVolume: '',
    totalChapters: '',
    links: const [],
    publishers: const [],
    genres: const [],
    tags: const [],
    lastUpdated: '',
  );
  return LibraryEntry(id: id, state: 'reading', series: series);
}

List<String> _sorted(String sortBy) {
  final entries = [
    _entry('undated'),
    _entry('2001', startDate: '2001-04-01', endDate: '2010-01-01'),
    _entry('1999', startDate: '1999-05-01', endDate: '2004-06-30'),
  ];
  LibrarySort.apply(entries, sortBy);
  return entries.map((e) => e.series.id).toList();
}

void main() {
  group('LibrarySort publication dates', () {
    test('start date sorts both ways with undated series last', () {
      expect(_sorted('published_start_date_desc'), ['2001', '1999', 'undated']);
      expect(_sorted('published_start_date_asc'), ['1999', '2001', 'undated']);
    });

    test('end date sorts both ways with undated series last', () {
      expect(_sorted('published_end_date_desc'), ['2001', '1999', 'undated']);
      expect(_sorted('published_end_date_asc'), ['1999', '2001', 'undated']);
    });

    test('library sort options offer them, but not trending', () {
      final keys = searchSortOptions(LocalizationService(), library: true).keys;
      expect(
        keys,
        containsAll([
          'published_start_date_desc',
          'published_start_date_asc',
          'published_end_date_desc',
          'published_end_date_asc',
        ]),
      );
      expect(keys, isNot(contains('trending_7d')));
    });
  });

  test('a random order holds across rebuilds of the same library', () {
    List<String> shuffled() {
      final entries = [for (var i = 0; i < 30; i++) _entry('$i')];
      LibrarySort.apply(entries, 'random');
      return [for (final e in entries) e.series.id];
    }

    expect(shuffled(), shuffled());
  });
}
