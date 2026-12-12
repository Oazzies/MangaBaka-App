import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';

/// Null unless every local filter reads the same on the server. Search, genres, tags, publishers,
/// staff, rating and year ranges and the licensed and anime flags all match differently locally.
abstract final class LibraryBulkFilterTranslator {
  static const _types = {'manga', 'novel', 'manhwa', 'manhua', 'oel', 'other'};
  static const _statuses = {
    'cancelled',
    'completed',
    'hiatus',
    'releasing',
    'unknown',
    'upcoming',
  };
  static const _ratings = {'safe', 'suggestive', 'erotica', 'pornographic'};
  static const _states = {
    'considering',
    'completed',
    'dropped',
    'paused',
    'plan_to_read',
    'reading',
    'rereading',
  };

  static LibraryBulkFilter? translate({
    required String query,
    required SearchFilters filters,
    required List<String> contentPreferences,
    String? state,
    int? listId,
  }) {
    final f = filters;
    if (query.trim().isNotEmpty) return null;
    final unmappable =
        f.genre.isNotEmpty ||
        f.genreNot.isNotEmpty ||
        f.tag.isNotEmpty ||
        f.tagNot.isNotEmpty ||
        f.staff.isNotEmpty ||
        f.publisher.isNotEmpty ||
        f.ratingLower != 0 ||
        f.ratingUpper != 100 ||
        f.publishedYearLower != null ||
        f.publishedYearUpper != null ||
        f.isLicensed != null ||
        f.hasAnime != null;
    if (unmappable) return null;
    if (state != null && !_states.contains(state)) return null;

    final type = _within(f.type, _types);
    final typeNot = _within(f.typeNot, _types);
    final status = _within(f.status, _statuses);
    final statusNot = _within(f.statusNot, _statuses);
    final prefs = _within(contentPreferences, _ratings);
    final rating = _within(f.contentRating, _ratings);
    final ratingNot = _within(f.contentRatingNot, _ratings);
    if (type == null ||
        typeNot == null ||
        status == null ||
        statusNot == null ||
        prefs == null ||
        rating == null ||
        ratingNot == null) {
      return null;
    }

    final allowed = prefs.isEmpty
        ? rating
        : rating.isEmpty
        ? prefs
        : [
            for (final r in prefs)
              if (rating.contains(r)) r,
          ];
    if (allowed.isEmpty && (prefs.isNotEmpty || rating.isNotEmpty)) {
      return null;
    }

    return LibraryBulkFilter(
      type: type,
      typeNot: typeNot,
      status: status,
      statusNot: statusNot,
      contentRating: allowed,
      notContentRating: ratingNot,
      state: [?state],
      lists: [?listId],
    );
  }

  /// Lowercased, or null when any value is outside the server's enum.
  static List<String>? _within(List<String> values, Set<String> allowed) {
    final out = [for (final v in values) v.toLowerCase()];
    return out.every(allowed.contains) ? out : null;
  }
}
