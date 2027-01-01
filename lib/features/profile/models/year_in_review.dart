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

  YearHighlights shareable(Set<String> privateIds) => _highlights([
    for (final s in series)
      if (s.forEveryone && !privateIds.contains(s.series.id)) s,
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

/// [cards] may reach past the year. Series rated in [hiddenRatings] are left out altogether.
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
  final bySeries = <String, List<ActivitySeriesCard>>{};
  for (final card in cards) {
    if (!isInYear(card, year) || hidden(card.series)) continue;
    final owned = library[card.series.id];
    if (owned != null && hidden(owned.series)) continue;
    shown.add(card);
    (bySeries[card.series.id] ??= []).add(card);
  }

  var finished = 0;
  final series = <YearSeries>[];
  for (final MapEntry(key: id, value: own) in bySeries.entries) {
    num chapters = 0;
    num volumes = 0;
    for (final card in own) {
      final read = readingIn(card);
      chapters += read.chapters;
      volumes += read.volumes;
    }
    final done = own.any(isFinish);
    if (done) finished++;
    if (!done && chapters <= 0 && volumes <= 0) continue;
    final owned = library[id];
    series.add((
      series: owned?.series ?? own.first.series,
      rating: owned?.rating ?? 0,
      chapters: chapters,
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
    months: readingPerMonth(
      shown,
      first: DateTime(year),
      last: DateTime(year, DateTime.december),
    ),
    finished: finished,
    series: series,
  );
}

/// An unknown content rating is not mild.
bool _isMild(Series series) =>
    const {'safe', 'suggestive'}.contains(series.contentRating.toLowerCase());

bool isInYear(ActivityCard card, int year) =>
    (card.endedAt ?? card.startedAt)?.toLocal().year == year;

bool isFinish(ActivitySeriesCard card) => card.state?.to == 'completed';

bool isReading(ActivitySeriesCard card) {
  final read = readingIn(card);
  return isFinish(card) || read.chapters > 0 || read.volumes > 0;
}
