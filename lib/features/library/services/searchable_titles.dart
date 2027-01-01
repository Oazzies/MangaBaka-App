import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The titles of a series, cleaned once: the whole library is searched again on every letter.
class SearchableTitles {
  SearchableTitles._(Series series)
    : main = SearchText(series.title),
      native = SearchText(series.nativeTitle),
      romanized = SearchText(series.romanizedTitle),
      secondary = [for (final t in series.secondaryTitles) SearchText(t)];

  static final Expando<SearchableTitles> _known = Expando();

  static SearchableTitles of(Series series) =>
      _known[series] ??= SearchableTitles._(series);

  final SearchText main;
  final SearchText native;
  final SearchText romanized;
  final List<SearchText> secondary;

  bool any(bool Function(SearchText title) test) =>
      test(main) || test(native) || test(romanized) || secondary.any(test);
}
