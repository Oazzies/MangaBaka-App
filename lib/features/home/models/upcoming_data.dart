import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

typedef UpcomingDay = ({DateTime? day, List<UpcomingRelease> releases});

/// The pages of `/works/upcoming` loaded so far, with what the works' series add to them.
class UpcomingData {
  final List<SeriesWork> works;
  final Map<String, UpcomingSeries> series;

  /// Series in the user's library, with the cover the local copy holds.
  final Map<String, String> libraryCovers;

  /// How far into the API's date-ordered list this reaches, rows that were left out included.
  final int rows;

  /// The length of that whole list, once a full look has told it.
  final int? total;

  final bool hasMore;

  /// Set when every release up to this day was asked for, however few there were.
  final DateTime? completeTo;

  /// When its first page was asked for: the API's list always starts at that day.
  final DateTime? loadedAt;

  UpcomingData({
    required this.works,
    this.series = const {},
    this.libraryCovers = const {},
    this.rows = 0,
    this.total,
    this.hasMore = false,
    this.completeTo,
    this.loadedAt,
  });

  static final UpcomingData empty = UpcomingData(works: const []);

  late final List<UpcomingRelease> releases = UpcomingRelease.merge(works);

  UpcomingSeries? seriesOf(SeriesWork work) =>
      work.seriesId == null ? null : series['${work.seriesId}'];

  bool isInLibrary(SeriesWork work) =>
      work.seriesId != null && libraryCovers.containsKey('${work.seriesId}');

  String? coverFor(SeriesWork work) {
    for (final url in [
      work.imageUrl,
      seriesOf(work)?.coverUrl,
      libraryCovers['${work.seriesId}'],
    ]) {
      if (url != null && url.isNotEmpty) return url;
    }
    return null;
  }

  String titleOf(SeriesWork work) {
    final own = work.seriesTitle ?? '';
    if (own.isNotEmpty) return own;
    final series = seriesOf(work)?.title ?? '';
    return series.isNotEmpty ? series : work.subTitle;
  }

  /// What is known of a work's series, to open or preview it before the rest is loaded.
  Series stubSeries(SeriesWork work) {
    final info = seriesOf(work);
    final cover = coverFor(work) ?? '';
    return Series(
      id: '${work.seriesId ?? ''}',
      state: '',
      title: titleOf(work),
      nativeTitle: '',
      romanizedTitle: '',
      secondaryTitles: const [],
      coverUrl: cover,
      rawCoverUrl: cover,
      authors: const [],
      artists: const [],
      description: '',
      year: '',
      status: '',
      isLicensed: '',
      hasAnime: '',
      contentRating: info?.contentRating ?? '',
      type: info?.type ?? '',
      rating: '',
      finalVolume: '',
      totalChapters: '',
      links: const [],
      publishers: const [],
      genres: const [],
      tags: const [],
      lastUpdated: '',
    );
  }

  late final DateTime? lastDay = _lastDay();

  DateTime? _lastDay() {
    DateTime? last;
    for (final w in works) {
      final d = dayOf(w);
      if (d != null && (last == null || d.isAfter(last))) last = d;
    }
    return last;
  }

  /// Whether every release up to and on [day] is here.
  bool reaches(DateTime day) =>
      !hasMore ||
      (lastDay?.isAfter(day) ?? false) ||
      !(completeTo?.isBefore(day) ?? true);

  /// The user's own releases up to and on [day], the soonest first.
  List<UpcomingRelease> libraryUntil(DateTime day) => [
    for (final group in byDay(releases.where((r) => isInLibrary(r.work))))
      if (group.day != null && !group.day!.isAfter(day)) ...group.releases,
  ];

  /// Days in order, the undated last; within a day the most popular series first.
  List<UpcomingDay> byDay(Iterable<UpcomingRelease> releases) {
    final byDay = <DateTime?, List<UpcomingRelease>>{};
    for (final r in releases) {
      byDay.putIfAbsent(dayOf(r.work), () => []).add(r);
    }
    for (final list in byDay.values) {
      _sortByPopularity(list);
    }
    final days = byDay.keys.whereType<DateTime>().toList()..sort();
    return [
      for (final d in days) (day: d, releases: byDay[d]!),
      if (byDay[null] case final undated?) (day: null, releases: undated),
    ];
  }

  void _sortByPopularity(List<UpcomingRelease> releases) {
    const unranked = 1 << 31;
    int rank(UpcomingRelease r) => seriesOf(r.work)?.popularityRank ?? unranked;
    final order = {for (var i = 0; i < releases.length; i++) releases[i]: i};
    releases.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : order[a]!.compareTo(order[b]!);
    });
  }

  static DateTime? dayOf(SeriesWork work) {
    final raw = work.releaseDate;
    if (raw.length < 10) return null;
    final d = DateTime.tryParse(raw.substring(0, 10));
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }
}
