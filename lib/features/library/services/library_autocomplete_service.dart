import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/searchable_titles.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';

class LibraryAutocompleteService {
  static const int maxResults = 6;

  /// [contentPreferences] hides what the library list hides, so a suggestion never names a
  /// series the reader chose not to see.
  List<AutocompleteSeriesResult> search(
    String query,
    List<LibraryEntry> allEntries, {
    List<String> contentPreferences = const [],
  }) {
    if (query.trim().isEmpty) return [];

    final prepared = SearchUtils.prepare(query);

    final scored = <_ScoredMatch>[];

    for (final entry in allEntries) {
      final series = entry.series;
      if (contentPreferences.isNotEmpty &&
          !contentPreferences.contains(series.contentRating.toLowerCase())) {
        continue;
      }

      final titles = SearchableTitles.of(series);
      int score = 0;
      if (prepared.startsWithText(titles.main)) {
        score = 100;
      } else if (prepared.startsWithText(titles.native) ||
          prepared.startsWithText(titles.romanized)) {
        score = 90;
      } else if (titles.secondary.any(prepared.startsWithText)) {
        score = 80;
      } else if (prepared.matchesText(titles.main)) {
        score = 50;
      } else if (prepared.matchesText(titles.native) ||
          prepared.matchesText(titles.romanized)) {
        score = 40;
      } else if (titles.secondary.any(prepared.matchesText)) {
        score = 30;
      }

      if (score > 0) {
        scored.add(_ScoredMatch(score: score, entry: entry));
      }
    }

    scored.sort((a, b) {
      if (b.score != a.score) return b.score.compareTo(a.score);
      return a.entry.series.title.length.compareTo(b.entry.series.title.length);
    });

    final topMatches = scored.take(maxResults);

    return topMatches.map((match) {
      final series = match.entry.series;

      int? year;
      if (series.year.isNotEmpty) {
        year = int.tryParse(
          series.year.length >= 4 ? series.year.substring(0, 4) : series.year,
        );
      }

      final List<String> allTitles = [
        series.title,
        series.nativeTitle,
        series.romanizedTitle,
        ...series.secondaryTitles,
      ].where((t) => t.isNotEmpty).toSet().toList();

      return AutocompleteSeriesResult(
        id: int.tryParse(series.id) ?? 0,
        title: series.title,
        thumbnailUrl: series.coverUrl,
        type: series.type,
        year: year,
        genres: series.genres.take(3).toList(),
        allTitles: allTitles,
      );
    }).toList();
  }
}

class _ScoredMatch {
  final int score;
  final LibraryEntry entry;
  _ScoredMatch({required this.score, required this.entry});
}
