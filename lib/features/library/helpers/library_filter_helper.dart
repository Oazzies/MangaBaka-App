import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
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

        if (f.isLicensed != null) {
          final isLicensed =
              entry.series.isLicensed.toLowerCase() == 'yes' ||
              entry.series.isLicensed == '1' ||
              entry.series.isLicensed.toLowerCase() == 'true';
          if (f.isLicensed != isLicensed) return false;
        }
      }

      return true;
    }).toList();

    final sortBy = _sortBy;
    if (sortBy != null && sortBy.isNotEmpty) {
      if (sortBy == 'random') {
        filtered.shuffle();
      } else {
        filtered.sort((a, b) {
          switch (sortBy) {
            case 'name_asc':
              return _byTitle(a, b);
            case 'name_desc':
              return _byTitle(b, a);
            case 'my_score_desc':
              return _byUserScore(a, b, descending: true);
            case 'my_score_asc':
              return _byUserScore(a, b, descending: false);
            case 'popularity_desc':
            case 'rating_desc':
            case 'score_desc':
              final ra = double.tryParse(a.series.rating) ?? 0.0;
              final rb = double.tryParse(b.series.rating) ?? 0.0;
              return rb.compareTo(ra);
            case 'popularity_asc':
            case 'rating_asc':
            case 'score_asc':
              final ra = double.tryParse(a.series.rating) ?? 0.0;
              final rb = double.tryParse(b.series.rating) ?? 0.0;
              return ra.compareTo(rb);
            case 'last_updated':
              return b.series.lastUpdated.compareTo(a.series.lastUpdated);
            case 'created_at':
              return _byNewest(a, b, a.createdAt, b.createdAt);
            case 'updated_at':
              return _byNewest(a, b, a.updatedAt, b.updatedAt);
            case 'chapters_desc':
              final ca = int.tryParse(a.series.totalChapters) ?? 0;
              final cb = int.tryParse(b.series.totalChapters) ?? 0;
              return cb.compareTo(ca);
            case 'chapters_asc':
              final ca = int.tryParse(a.series.totalChapters) ?? 0;
              final cb = int.tryParse(b.series.totalChapters) ?? 0;
              return ca.compareTo(cb);
            case 'unread_desc':
              final ua =
                  (int.tryParse(a.series.totalChapters) ?? 0) -
                  (a.progressChapter ?? 0);
              final ub =
                  (int.tryParse(b.series.totalChapters) ?? 0) -
                  (b.progressChapter ?? 0);
              return ub.compareTo(ua);
            case 'unread_asc':
              final ua =
                  (int.tryParse(a.series.totalChapters) ?? 0) -
                  (a.progressChapter ?? 0);
              final ub =
                  (int.tryParse(b.series.totalChapters) ?? 0) -
                  (b.progressChapter ?? 0);
              return ua.compareTo(ub);
            default:
              return 0;
          }
        });
      }
    }

    return _cachedFiltered =
        frozenOrder?.apply(filtered, _orderContext) ?? filtered;
  }

  static int _byTitle(LibraryEntry a, LibraryEntry b) {
    final byLower = a.series.title.toLowerCase().compareTo(
      b.series.title.toLowerCase(),
    );
    return byLower != 0 ? byLower : a.series.title.compareTo(b.series.title);
  }

  static int _byNewest(
    LibraryEntry a,
    LibraryEntry b,
    DateTime? atA,
    DateTime? atB,
  ) {
    if (atA == null && atB == null) return _byTitle(a, b);
    if (atA == null) return 1;
    if (atB == null) return -1;
    final cmp = atB.compareTo(atA);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }

  static int _byUserScore(
    LibraryEntry a,
    LibraryEntry b, {
    required bool descending,
  }) {
    final ra = (a.rating != null && a.rating! > 0) ? a.rating! : null;
    final rb = (b.rating != null && b.rating! > 0) ? b.rating! : null;
    if (ra == null && rb == null) return _byTitle(a, b);
    if (ra == null) return 1;
    if (rb == null) return -1;
    final cmp = descending ? rb.compareTo(ra) : ra.compareTo(rb);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }

  static String _tabOf(LibraryEntry entry) {
    final state = StateNormalizer.normalize(entry.state);
    return LibraryScreenConstants.knownStates.contains(state)
        ? state
        : 'reading';
  }

  /// [frozen] holds this one tab's rows in place, apart from the other tabs.
  List<LibraryEntry> getByTab(String tabKey, {LibraryOrderFreeze? frozen}) {
    final items = getFilteredAndSorted()
        .where((e) => _tabOf(e) == tabKey)
        .toList();
    return frozen?.apply(items, _orderContext) ?? items;
  }

  Map<String, int> countsByTab() {
    final counts = <String, int>{};
    for (final entry in getFilteredAndSorted()) {
      counts.update(_tabOf(entry), (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }
}
