import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/services/library_sort.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/services/state_normalizer.dart';

class LibraryFilterHelper {
  final List<LibraryEntry> allEntries;
  final String query;
  final List<String> contentPreferences;
  final SearchFilters? filters;

  LibraryFilterHelper({
    required this.allEntries,
    required this.query,
    required this.contentPreferences,
    this.filters,
  });

  List<LibraryEntry>? _cachedFiltered;

  List<LibraryEntry> getFilteredAndSorted() {
    if (_cachedFiltered != null) return _cachedFiltered!;

    // Runs on every keystroke against the whole library, so inputs are prepared once.
    final preparedQuery = SearchUtils.prepare(query);
    final f = filters;
    final typeLower =
        f?.type.map((t) => t.toLowerCase()).toSet() ?? const <String>{};
    final typeNotLower =
        f?.typeNot.map((t) => t.toLowerCase()).toSet() ?? const <String>{};
    final statusLower =
        f?.status.map((s) => s.toLowerCase()).toSet() ?? const <String>{};
    final statusNotLower =
        f?.statusNot.map((s) => s.toLowerCase()).toSet() ?? const <String>{};
    final genreLower =
        f?.genre.map((g) => g.toLowerCase()).toList() ?? const <String>[];
    final genreNotLower =
        f?.genreNot.map((g) => g.toLowerCase()).toList() ?? const <String>[];
    final tagLower =
        f?.tag.map((t) => t.toLowerCase()).toList() ?? const <String>[];
    final tagNotLower =
        f?.tagNot.map((t) => t.toLowerCase()).toList() ?? const <String>[];
    final ratingLower =
        f?.contentRating.map((r) => r.toLowerCase()).toSet() ??
        const <String>{};
    final ratingNotLower =
        f?.contentRatingNot.map((r) => r.toLowerCase()).toSet() ??
        const <String>{};
    final publisherLower =
        f?.publisher.map((p) => p.toLowerCase()).toList() ?? const <String>[];

    final List<LibraryEntry> filtered = allEntries.where((entry) {
      final matchesQuery =
          preparedQuery.isEmpty ||
          preparedQuery.matches(entry.series.title) ||
          preparedQuery.matches(entry.series.nativeTitle) ||
          preparedQuery.matches(entry.series.romanizedTitle) ||
          entry.series.secondaryTitles.any(preparedQuery.matches);
      if (!matchesQuery) return false;

      final matchesRating =
          contentPreferences.isEmpty ||
          contentPreferences.contains(entry.series.contentRating.toLowerCase());
      if (!matchesRating) return false;

      if (f != null) {
        if (typeLower.isNotEmpty &&
            !typeLower.contains(entry.series.type.toLowerCase())) {
          return false;
        }
        if (typeNotLower.isNotEmpty &&
            typeNotLower.contains(entry.series.type.toLowerCase())) {
          return false;
        }

        if (statusLower.isNotEmpty &&
            !statusLower.contains(entry.series.status.toLowerCase())) {
          return false;
        }
        if (statusNotLower.isNotEmpty &&
            statusNotLower.contains(entry.series.status.toLowerCase())) {
          return false;
        }

        final rating = entry.series.contentRating.toLowerCase();
        if (ratingLower.isNotEmpty && !ratingLower.contains(rating)) {
          return false;
        }
        if (ratingNotLower.contains(rating)) return false;

        if (publisherLower.isNotEmpty) {
          final names = entry.series.publishers.map((p) => p.toLowerCase());
          if (!publisherLower.any((p) => names.any((n) => n.contains(p)))) {
            return false;
          }
        }

        if (genreLower.isNotEmpty || genreNotLower.isNotEmpty) {
          final entryGenres = entry.series.genres
              .map((g) => g.toLowerCase())
              .toSet();
          if (genreLower.isNotEmpty &&
              !genreLower.every(entryGenres.contains)) {
            return false;
          }
          if (genreNotLower.isNotEmpty &&
              genreNotLower.any(entryGenres.contains)) {
            return false;
          }
        }

        if (tagLower.isNotEmpty || tagNotLower.isNotEmpty) {
          final entryTags = entry.series.tags
              .map((t) => t.toLowerCase())
              .toSet();
          if (tagLower.isNotEmpty) {
            if (f.tagMode == 'and') {
              if (!tagLower.every(entryTags.contains)) return false;
            } else {
              if (!tagLower.any(entryTags.contains)) return false;
            }
          }
          if (tagNotLower.isNotEmpty && tagNotLower.any(entryTags.contains)) {
            return false;
          }
        }

        final rawRating = double.tryParse(entry.series.rating) ?? 0.0;
        final seriesRating = rawRating <= 10.0 ? rawRating * 10 : rawRating;
        if (seriesRating < f.ratingLower || seriesRating > f.ratingUpper) {
          return false;
        }

        if (f.publishedYearLower != null || f.publishedYearUpper != null) {
          final seriesYear = int.tryParse(entry.series.year);
          if (seriesYear != null) {
            if (f.publishedYearLower != null &&
                seriesYear < f.publishedYearLower!) {
              return false;
            }
            if (f.publishedYearUpper != null &&
                seriesYear > f.publishedYearUpper!) {
              return false;
            }
          } else if (f.publishedYearLower != null ||
              f.publishedYearUpper != null) {
            return false;
          }
        }

        if (f.isLicensed != null &&
            f.isLicensed != _isYes(entry.series.isLicensed)) {
          return false;
        }
        if (f.hasAnime != null &&
            f.hasAnime != _isYes(entry.series.hasAnime)) {
          return false;
        }
      }

      return true;
    }).toList();

    final sortBy = filters?.sortBy;
    if (sortBy != null && sortBy.isNotEmpty) {
      LibrarySort.apply(filtered, sortBy);
    }

    _cachedFiltered = filtered;
    return filtered;
  }

  static bool _isYes(String value) {
    final v = value.toLowerCase();
    return v == 'yes' || v == '1' || v == 'true';
  }

  List<LibraryEntry> getByTab(String tabKey) {
    final filtered = getFilteredAndSorted();

    return filtered.where((entry) {
      var state = StateNormalizer.normalize(entry.state);
      if (!LibraryScreenConstants.knownStates.contains(state)) {
        state = 'reading';
      }

      return state == tabKey;
    }).toList();
  }
}
