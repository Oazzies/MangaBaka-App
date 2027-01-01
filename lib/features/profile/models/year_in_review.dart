import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// A series as the library holds it. [rating] is 0 when it has none.
typedef LibraryRead = ({Series series, int rating});

/// [forEveryone] is false for a private or adult series, which only its reader may see.
typedef YearSeries = ({
  Series series,
  int rating,
  num chapters,
  bool forEveryone,
});

typedef YearHighlights = ({
  List<({String name, int count})> genres,
  List<YearSeries> rated,
});

class YearInReview {
  static const int _ratedCount = 5;

  final int year;

  /// The account it was read from.
  final String owner;

  /// From the first month with reading to December. Empty when none has any.
  final List<ReadingMonth> months;
  final int finished;

  /// Everything read, best rated first.
  final List<YearSeries> series;

  const YearInReview({
    required this.year,
    required this.owner,
    required this.months,
    required this.finished,
    required this.series,
  });

  num get chapters => months.fold(0, (sum, m) => sum + m.chapters);
  num get volumes => months.fold(0, (sum, m) => sum + m.volumes);
  bool get isEmpty => months.isEmpty && finished == 0;

  YearHighlights get highlights => _highlights(series, genres: 5);

  /// [publicIds] are the series in the library that others may see right now.
  YearHighlights shareable(Set<String> publicIds) => _highlights([
    for (final s in series)
      if (s.forEveryone && publicIds.contains(s.series.id)) s,
  ], genres: 3);

  static YearHighlights _highlights(
    List<YearSeries> series, {
    required int genres,
  }) {
    final counts = <String, int>{};
    for (final s in series) {
      for (final genre in s.series.genres.toSet()) {
        if (genre.isNotEmpty) counts[genre] = (counts[genre] ?? 0) + 1;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return (
      genres: [
        for (final e in sorted.take(genres)) (name: e.key, count: e.value),
      ],
      rated: [
        for (final s in series.where((s) => s.rating > 0).take(_ratedCount)) s,
      ],
    );
  }
}

/// [cards] go on past the year, for what was put right later. Series rated in [hiddenRatings]
/// are left out altogether.
YearInReview buildYearInReview(
  int year, {
  required String owner,
  required Iterable<ActivitySeriesCard> cards,
  required Map<String, LibraryRead> library,
  required Set<String> hiddenRatings,
}) {
  bool hidden(Series series) =>
      hiddenRatings.contains(series.contentRating.toLowerCase());

  final shown = <ActivitySeriesCard>[];
  var last = DateTime(year, DateTime.december);
  final bySeries = <String, List<ActivitySeriesCard>>{};
  for (final card in cards) {
    final at = _timeOf(card);
    if (at == null || at.year < year || hidden(card.series)) continue;
    final owned = library[card.series.id];
    if (owned != null && hidden(owned.series)) continue;
    shown.add(card);
    if (at.isAfter(last)) last = at;
    (bySeries[card.series.id] ??= []).add(card);
  }

  List<ReadingMonth> monthsOf(List<ActivitySeriesCard> cards) => [
    for (final m in readingPerMonth(cards, first: DateTime(year), last: last))
      if (m.month.year == year) m,
  ];

  var finished = 0;
  final series = <YearSeries>[];
  for (final MapEntry(key: id, value: own) in bySeries.entries) {
    final months = monthsOf(own);
    final done = _finished(own, year);
    if (done) finished++;
    if (!done && months.isEmpty) continue;
    final owned = library[id];
    series.add((
      series: owned?.series ?? own.first.series,
      rating: owned?.rating ?? 0,
      chapters: months.fold(0, (sum, m) => sum + m.chapters),
      forEveryone:
          own.every((c) => !(c.isPrivate ?? false) && _isMild(c.series)) &&
          (owned == null || _isMild(owned.series)),
    ));
  }
  series.sort((a, b) {
    final byRating = b.rating.compareTo(a.rating);
    if (byRating != 0) return byRating;
    final byChapters = b.chapters.compareTo(a.chapters);
    return byChapters != 0
        ? byChapters
        : a.series.title.compareTo(b.series.title);
  });

  return YearInReview(
    year: year,
    owner: owner,
    months: monthsOf(shown),
    finished: finished,
    series: series,
  );
}

/// A finish taken back within days was a slip.
bool _finished(List<ActivitySeriesCard> own, int year) {
  final changes = [
    for (final card in own)
      if (card.state?.to case final state?) (at: _timeOf(card)!, state: state),
  ]..sort((a, b) => a.at.compareTo(b.at));
  for (final (i, change) in changes.indexed) {
    if (change.state != 'completed' || change.at.year != year) continue;
    final next = changes.elementAtOrNull(i + 1);
    if (next == null ||
        next.state == 'rereading' ||
        next.at.difference(change.at) > const Duration(days: 3)) {
      return true;
    }
  }
  return false;
}

/// An unknown content rating is not mild.
bool _isMild(Series series) =>
    const {'safe', 'suggestive'}.contains(series.contentRating.toLowerCase());

DateTime? _timeOf(ActivityCard card) =>
    (card.endedAt ?? card.startedAt)?.toLocal();

bool isInYear(ActivityCard card, int year) => _timeOf(card)?.year == year;

/// Whether [card] alone says that something was read or finished.
bool isReading(ActivitySeriesCard card) {
  bool rose(ActivityChange<num>? change) =>
      (change?.to ?? 0) > (change?.from ?? 0);
  return _isFinish(card) || rose(card.chapter) || rose(card.volume);
}

bool _isFinish(ActivitySeriesCard card) => card.state?.to == 'completed';
