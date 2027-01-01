import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';

import 'activity_fixtures.dart';

abstract final class StatisticsFixtures {
  static LibraryEntryWithSeries entry(
    String id,
    String title, {
    int? rating,
    int? rereads,
    String genres = '[]',
    String contentRating = 'safe',
    String coverUrl = '',
  }) => LibraryEntryWithSeries(
    libraryEntry: LibraryEntriesTableData(
      id: 'e$id',
      state: 'completed',
      seriesId: id,
      rating: rating,
      numberOfRereads: rereads,
    ),
    series: SeriesTableData(
      id: id,
      title: title,
      coverUrl: coverUrl,
      description: '',
      secondaryTitles: '[]',
      authors: '[]',
      artists: '[]',
      links: '[]',
      publishers: '[]',
      genres: genres,
      tags: '[]',
      contentRating: contentRating,
    ),
  );

  static LibraryStatistics get full => (
    totals: (
      totalSeries: 312,
      chaptersRead: 18457,
      volumesRead: 640,
      totalRereads: 12,
      meanScore: 74.6,
      completionRate: 41.3,
      finishRate: 88.9,
    ),
    highestRated: entry('1', 'Vagabond', rating: 100),
    mostReread: entry('2', 'Yotsuba&!', rereads: 4),
    topPublishers: const [
      (name: 'Shueisha', count: 48),
      (name: 'Kodansha', count: 31),
      (name: 'VIZ Media', count: 12),
    ],
    topGenres: const [
      (name: 'action', count: 120),
      (name: 'drama', count: 96),
      (name: 'slice_of_life', count: 41),
      (name: 'romance', count: 8),
    ],
    scoreSpread: const [0, 1, 0, 3, 9, 22, 61, 84, 40, 11],
  );

  /// One card per month, the newest in [last], of [chapters] chapters and a tenth as many volumes.
  static List<ActivitySeriesCard> monthly(DateTime last, List<int> chapters) =>
      [
        for (final (i, n) in chapters.reversed.indexed)
          card(
            i + 1,
            DateTime(last.year, last.month - i, 1, 12),
            chapters: n,
            volumes: n ~/ 10,
          ),
      ];

  static ActivitySeriesCard card(
    int seriesId,
    DateTime at, {
    int chapters = 0,
    int volumes = 0,
    String? state,
    String contentRating = 'safe',
    bool? isPrivate,
  }) {
    final when = at.toUtc().toIso8601String();
    final json = ActivityFixtures.seriesCard(
      seriesId,
      contentRating: contentRating,
      started: when,
      ended: when,
      state: state == null ? null : {'from': 'reading', 'to': state},
      rating: null,
      progress: {
        'chapter': chapters == 0 ? null : {'from': null, 'to': chapters},
        'volume': volumes == 0 ? null : {'from': null, 'to': volumes},
      },
    );
    json['id'] = '3h:s:$seriesId:$when';
    if (isPrivate != null) json['is_private'] = isPrivate;
    return ActivityCard.tryParse(json)! as ActivitySeriesCard;
  }
}

class FakeStatistics extends Fake implements StatisticsService {
  LibraryStatistics result;

  FakeStatistics(this.result);

  @override
  Future<LibraryStatistics> getStatistics({
    List<String>? contentPreferences,
    bool highlights = true,
  }) async => result;
}

class FakeReadingHistory extends Fake implements ReadingHistoryService {
  List<ActivitySeriesCard> cards;
  Object? failure;

  /// Answers wait for it while set.
  Future<void>? hold;
  final List<DateTime> asked = [];

  FakeReadingHistory(this.cards);

  @override
  Future<List<ActivitySeriesCard>> since(DateTime from) async {
    asked.add(from);
    await hold;
    if (failure case final failure?) throw failure;
    return [
      for (final c in cards)
        if (!c.endedAt!.isBefore(from)) c,
    ];
  }

  @override
  Future<bool> hasAny(
    DateTime from,
    bool Function(ActivitySeriesCard card) test,
  ) async => (await since(from)).any(test);

  @override
  void dispose() {}
}
