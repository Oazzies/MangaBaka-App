import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

enum MatchStatus {
  /// Certain enough to import without asking.
  found,

  /// There are [SeriesMatch.candidates], but someone has to say which.
  choose,

  notFound,

  /// Could not be looked up this time.
  failed,
}

@immutable
class SeriesMatch {
  const SeriesMatch.found(Series this.series, {this.candidates = const []})
    : status = MatchStatus.found;

  const SeriesMatch.choose(this.candidates)
    : status = MatchStatus.choose,
      series = null;

  const SeriesMatch.notFound()
    : status = MatchStatus.notFound,
      series = null,
      candidates = const [];

  const SeriesMatch.failed()
    : status = MatchStatus.failed,
      series = null,
      candidates = const [];

  final MatchStatus status;
  final Series? series;

  /// Likeliest first.
  final List<Series> candidates;
}
