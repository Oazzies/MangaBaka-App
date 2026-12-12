import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_filter_translator.dart';

void main() {
  LibraryBulkFilter? translate({
    String query = '',
    SearchFilters? filters,
    List<String> prefs = const ['safe', 'suggestive'],
    String? state,
    int? listId,
  }) => LibraryBulkFilterTranslator.translate(
    query: query,
    filters: filters ?? SearchFilters(),
    contentPreferences: prefs,
    state: state,
    listId: listId,
  );

  group('maps one to one', () {
    test('no filters sends only the content preferences', () {
      expect(translate()!.toJson(), {
        'content_rating': ['safe', 'suggestive'],
      });
    });

    test('empty preferences send no content rating', () {
      expect(translate(prefs: const [])!.toJson(), isEmpty);
    });

    test('tab state and list scope', () {
      expect(translate(state: 'plan_to_read', listId: 9)!.toJson(), {
        'content_rating': ['safe', 'suggestive'],
        'state': ['plan_to_read'],
        'list': ['9'],
      });
    });

    test('type and publication status, included and excluded', () {
      final filter = translate(
        filters: SearchFilters(
          type: ['Manga'],
          typeNot: ['novel'],
          status: ['releasing'],
          statusNot: ['hiatus', 'cancelled'],
        ),
      )!;
      expect(filter.type, ['manga']);
      expect(filter.typeNot, ['novel']);
      expect(filter.status, ['releasing']);
      expect(filter.statusNot, ['hiatus', 'cancelled']);
    });

    test('a content rating filter narrows the preferences', () {
      final filter = translate(
        prefs: const ['safe', 'suggestive', 'erotica'],
        filters: SearchFilters(
          contentRating: ['suggestive', 'pornographic'],
          contentRatingNot: ['safe'],
        ),
      )!;
      expect(filter.contentRating, ['suggestive']);
      expect(filter.notContentRating, ['safe']);
    });

    test('a content rating filter with no preferences passes through', () {
      final filter = translate(
        prefs: const [],
        filters: SearchFilters(contentRating: ['erotica']),
      )!;
      expect(filter.contentRating, ['erotica']);
    });

    test('sort and a lone tag mode change nothing', () {
      expect(
        translate(
          filters: SearchFilters(sortBy: 'rating_desc', tagMode: 'or'),
        ),
        translate(),
      );
    });

    test('whitespace is not a search', () {
      expect(translate(query: '   '), isNotNull);
    });
  });

  group('refuses what does not map', () {
    final refused = <String, SearchFilters>{
      'genre': SearchFilters(genre: ['action']),
      'genre_not': SearchFilters(genreNot: ['horror']),
      'tag': SearchFilters(tag: ['Time Travel']),
      'tag_not': SearchFilters(tagNot: ['Gore']),
      'publisher': SearchFilters(publisher: ['Kodansha']),
      'staff': SearchFilters(staff: ['Oda']),
      'rating lower': SearchFilters(ratingLower: 50),
      'rating upper': SearchFilters(ratingUpper: 90),
      'year lower': SearchFilters(publishedYearLower: 2001),
      'year upper': SearchFilters(publishedYearUpper: 2010),
      'licensed': SearchFilters(isLicensed: true),
      'anime': SearchFilters(hasAnime: false),
      'unknown type': SearchFilters(type: ['webtoon']),
      'unknown status': SearchFilters(status: ['finished']),
      'unknown rating': SearchFilters(contentRating: ['adult']),
    };
    for (final e in refused.entries) {
      test(e.key, () => expect(translate(filters: e.value), isNull));
    }

    test('text search', () {
      expect(translate(query: 'berserk'), isNull);
    });

    test('a rating filter outside the preferences', () {
      expect(
        translate(filters: SearchFilters(contentRating: ['pornographic'])),
        isNull,
      );
    });

    test('an unknown preference', () {
      expect(translate(prefs: const ['safe', 'mature']), isNull);
    });

    test('an unknown tab state', () {
      expect(translate(state: 'on_hold'), isNull);
    });
  });
}
