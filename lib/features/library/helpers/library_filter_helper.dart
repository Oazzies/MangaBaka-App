import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/services/library_sort.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/services/state_normalizer.dart';

class LibraryFilterHelper {
  final List<LibraryEntry> allEntries;
  final String query;
  final List<String> contentPreferences;
  final SearchFilters? filters;
  final String? defaultSortBy;
  final LibraryOrderFreeze? frozenOrder;
  final Object? orderScope;

  LibraryFilterHelper({
    required this.allEntries,
    required this.query,
    required this.contentPreferences,
    this.filters,
    this.defaultSortBy,
    this.frozenOrder,
    this.orderScope,
  });

  List<LibraryEntry>? _cachedFiltered;

  late final String? _sortBy = switch (filters?.sortBy) {
    final picked? when picked.isNotEmpty => picked,
    _ => defaultSortBy,
  };

  Object get _orderContext => (query, filters, _sortBy, orderScope);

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

    final sortBy = _sortBy;
    if (sortBy != null && sortBy.isNotEmpty) {
      LibrarySort.apply(filtered, sortBy);
    }

    return _cachedFiltered =
        frozenOrder?.apply(filtered, _orderContext) ?? filtered;
  }

  static bool _isYes(String value) {
    final v = value.toLowerCase();
    return v == 'yes' || v == '1' || v == 'true';
  }

  static String _tabOf(LibraryEntry entry) {
    final state = StateNormalizer.normalize(entry.state);
    return LibraryScreenConstants.knownStates.contains(state)
        ? state
        : 'reading';
  }

  late final Map<String, List<LibraryEntry>> _byTab = () {
    final out = <String, List<LibraryEntry>>{};
    for (final entry in getFilteredAndSorted()) {
      (out[_tabOf(entry)] ??= []).add(entry);
    }
    return out;
  }();

  final Map<String, (LibraryOrderFreeze, int, List<LibraryEntry>)> _frozenTabs =
      {};

  /// [frozen] holds this one tab's rows in place, apart from the other tabs.
  List<LibraryEntry> getByTab(String tabKey, {LibraryOrderFreeze? frozen}) {
    final items = _byTab[tabKey] ?? const <LibraryEntry>[];
    if (frozen == null) return items;
    final cached = _frozenTabs[tabKey];
    if (cached != null &&
        identical(cached.$1, frozen) &&
        cached.$2 == frozen.revision) {
      return cached.$3;
    }
    final ordered = frozen.apply(items, _orderContext);
    _frozenTabs[tabKey] = (frozen, frozen.revision, ordered);
    return ordered;
  }

  late final Map<String, int> _counts = {
    for (final e in _byTab.entries) e.key: e.value.length,
  };

  Map<String, int> countsByTab() => _counts;
}
