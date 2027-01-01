import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';

void main() {
  group('SearchFilters', () {
    test('default values are correct', () {
      final filters = SearchFilters();
      expect(filters.type, isEmpty);
      expect(filters.status, isEmpty);
      expect(filters.genre, isEmpty);
      expect(filters.tag, isEmpty);
      expect(filters.sortBy, isNull);
      expect(filters.ratingLower, 0);
      expect(filters.ratingUpper, 100);
      expect(filters.tagMode, 'and');
    });

    test('copyWith updates values correctly', () {
      final filters = SearchFilters();
      final updated = filters.copyWith(
        type: ['manga'],
        sortBy: 'popularity_desc',
        ratingLower: 50,
      );

      expect(updated.type, ['manga']);
      expect(updated.sortBy, 'popularity_desc');
      expect(updated.ratingLower, 50);
      expect(updated.ratingUpper, 100);
    });

    test('toMap generates correct query parameters', () {
      final filters = SearchFilters(
        type: ['manga', 'manhwa'],
        status: ['ongoing'],
        genre: ['action'],
        sortBy: 'name_asc',
        ratingLower: 20,
        ratingUpper: 80,
        publishedYearLower: 2020,
        isLicensed: true,
      );

      final map = filters.toMap();

      expect(map['type'], ['manga', 'manhwa']);
      expect(map['status'], ['ongoing']);
      expect(map['genre'], ['action']);
      expect(map['sort_by'], 'name_asc');
      expect(map['rating_lower'], 20);
      expect(map['rating_upper'], 80);
      expect(map['published_start_date_lower'], '2020');
      expect(map['is_licensed'], true);
    });

    test('toMap excludes empty or default values', () {
      final filters = SearchFilters();
      final map = filters.toMap();

      expect(map.containsKey('type'), isFalse);
      expect(map.containsKey('rating_lower'), isFalse); // Default is 0
      expect(map.containsKey('rating_upper'), isFalse); // Default is 100
    });

    test('tag_mode is sent only when matching any tag', () {
      expect(SearchFilters(tag: ['1', '2']).toMap().containsKey('tag_mode'),
          isFalse);
      expect(
        SearchFilters(tag: ['1', '2'], tagMode: 'or').toMap()['tag_mode'],
        'or',
      );
    });

    test('matching any tag counts as an active filter', () {
      final filters = SearchFilters(tagMode: 'or');

      expect(filters.isEmpty, isFalse);
      expect(filters.activeFiltersCount, 1);
      expect(filters.copyWith(tagMode: 'and').isEmpty, isTrue);
    });

    test('a language counts as an active filter', () {
      final filters = SearchFilters(
        originalLanguageNot: ['ja'],
        availableLanguage: ['en', 'zh'],
      );

      expect(filters.isEmpty, isFalse);
      expect(filters.activeFiltersCount, 3);
    });

    test('every copy helper keeps the languages', () {
      final filters = SearchFilters(
        originalLanguage: ['ko'],
        originalLanguageNot: ['ja'],
        availableLanguage: ['en'],
        availableLanguageNot: ['es'],
      );

      for (final copy in [
        filters.copyWith(type: ['manga']),
        filters.copyWithSortBy('name_asc'),
        filters.copyWithIsLicensed(true),
        filters.copyWithHasAnime(true),
        filters.copyWithYear(publishedYearLower: 2020),
      ]) {
        expect(copy.originalLanguage, ['ko']);
        expect(copy.originalLanguageNot, ['ja']);
        expect(copy.availableLanguage, ['en']);
        expect(copy.availableLanguageNot, ['es']);
      }
    });

    test('a copy helper changes only its own field', () {
      final filters = SearchFilters(
        sortBy: 'name_asc',
        publishedYearLower: 2000,
        publishedYearUpper: 2010,
        isLicensed: true,
        hasAnime: false,
      );

      final sorted = filters.copyWithSortBy(null);
      expect(sorted.sortBy, isNull);
      expect(sorted.publishedYearLower, 2000);
      expect(sorted.publishedYearUpper, 2010);
      expect(sorted.isLicensed, isTrue);
      expect(sorted.hasAnime, isFalse);

      final dated = filters.copyWithYear(publishedYearUpper: 2020);
      expect(dated.publishedYearLower, isNull);
      expect(dated.publishedYearUpper, 2020);
      expect(dated.sortBy, 'name_asc');

      expect(filters.copyWithIsLicensed(null).isLicensed, isNull);
      expect(filters.copyWithIsLicensed(null).hasAnime, isFalse);
      expect(filters.copyWithHasAnime(null).hasAnime, isNull);
      expect(filters.copyWithHasAnime(null).isLicensed, isTrue);
    });

    test('every copy helper keeps the tag mode', () {
      final filters = SearchFilters(tagMode: 'or');

      expect(filters.copyWithSortBy('name_asc').tagMode, 'or');
      expect(filters.copyWithIsLicensed(true).tagMode, 'or');
      expect(filters.copyWithHasAnime(true).tagMode, 'or');
      expect(
        filters.copyWithYear(publishedYearLower: 2020).tagMode,
        'or',
      );
    });

    test('toMap adds rating_lower=1 when sorting by community rating if not set', () {
      final filters = SearchFilters(sortBy: 'score_desc');
      final map = filters.toMap();

      expect(map['sort_by'], 'score_desc');
      expect(map['rating_lower'], 1);
    });

    test('toMap respects explicit rating_lower when sorting by community rating', () {
      final filters = SearchFilters(sortBy: 'score_desc', ratingLower: 50);
      final map = filters.toMap();

      expect(map['sort_by'], 'score_desc');
      expect(map['rating_lower'], 50);
    });
  });
}
