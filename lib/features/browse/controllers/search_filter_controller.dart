import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/tri_state_chip.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

/// The genre and tag vocabularies behind a filter editor, and the edits every editor shares.
class SearchFilterController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  static const int minYear = 1950;
  static int get maxYear => DateTime.now().year + 1;

  final SeriesSearchService _searchService;

  SearchFilterController({required SeriesSearchService searchService})
    : _searchService = searchService;

  List<Map<String, dynamic>> _genres = const [];
  List<Map<String, dynamic>> _tags = const [];
  bool _loading = false;
  bool _loaded = false;
  bool _disposed = false;

  List<Map<String, dynamic>> get genres => _genres;
  List<Map<String, dynamic>> get tags => _tags;

  /// True until the first load settles, success or not.
  bool get isLoadingMetadata => !_loaded;

  /// A failure only empties the genre and tag pickers; every other filter still works.
  Future<void> loadMetadata() async {
    if (_loading) return;
    _loading = true;
    try {
      final results = await Future.wait([
        _searchService.getGenres(),
        _searchService.getTags(),
      ]);
      _genres = results[0];
      _tags = results[1];
    } catch (e, st) {
      _logger.fine('Failed to load filter vocabularies', e, st);
    } finally {
      _loading = false;
      _loaded = true;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static TriState stateOf(String value, List<String> inc, List<String> exc) {
    if (inc.contains(value)) return TriState.include;
    if (exc.contains(value)) return TriState.exclude;
    return TriState.off;
  }

  /// [value] moves to the list [next] names and leaves the other.
  static (List<String>, List<String>) apply(
    String value,
    TriState next,
    List<String> inc,
    List<String> exc,
  ) {
    final newInc = List<String>.from(inc)..remove(value);
    final newExc = List<String>.from(exc)..remove(value);
    if (next == TriState.include) newInc.add(value);
    if (next == TriState.exclude) newExc.add(value);
    return (newInc, newExc);
  }

  static RangeValues snapRating(RangeValues values, RatingSliderStep step) {
    double snap(double v) => ((v / step.stepValue).round() * step.stepValue)
        .toDouble()
        .clamp(0.0, 100.0);
    return RangeValues(snap(values.start), snap(values.end));
  }

  static RangeValues yearValues(SearchFilters filters) => RangeValues(
    (filters.publishedYearLower ?? minYear).toDouble(),
    (filters.publishedYearUpper ?? maxYear).toDouble(),
  );

  /// A thumb at either end means no bound, which plain `copyWith` cannot express.
  static SearchFilters withYears(SearchFilters filters, RangeValues values) {
    final lower = values.start.round();
    final upper = values.end.round();
    return filters.copyWithYear(
      publishedYearLower: lower <= minYear ? null : lower,
      publishedYearUpper: upper >= maxYear ? null : upper,
    );
  }
}
