import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';

import 'statistics_fixtures.dart';

abstract final class YearInReviewFixtures {
  static const List<(String, int, String)> _library = [
    ('Vagabond', 100, '["action","drama","historical"]'),
    ('Yotsuba&!', 97, '["comedy","slice_of_life"]'),
    (
      'The Girl I Saved on the Train Turned Out to Be My Childhood Friend',
      95,
      '["romance","comedy","slice_of_life"]',
    ),
    ('Witch Hat Atelier', 92, '["fantasy","drama"]'),
    ('Dorohedoro', 90, '["action","fantasy","horror"]'),
    ('Blue Period', 80, '["drama","slice_of_life"]'),
  ];

  /// Six series over the year, May the busiest; the first was finished.
  static YearInReview full({
    int year = 2026,
    int series = 6,
    bool covers = false,
  }) => buildYearInReview(
    year,
    owner: 'u1',
    cards: [
      for (final (i, chapters) in const [
        (0, 120),
        (1, 84),
        (2, 31),
        (3, 64),
        (4, 205),
        (5, 48),
        (6, 92),
        (7, 110),
        (8, 20),
        (9, 77),
        (10, 143),
        (11, 58),
      ])
        StatisticsFixtures.card(
          i % series + 1,
          DateTime(year, i + 1, 9, 12),
          chapters: chapters,
          volumes: chapters ~/ 10,
          state: i == 0 ? 'completed' : null,
        ),
    ],
    library: {
      for (final (i, (title, rating, genres)) in _library.indexed)
        '${i + 1}': (
          series: DbToApiMapper.seriesFromDb(
            StatisticsFixtures.entry(
              '${i + 1}',
              title,
              genres: genres,
              coverUrl: covers ? 'https://cdn.example.org/$i.jpg' : '',
            ).series,
          ),
          rating: rating,
        ),
    },
    hiddenRatings: const {},
  );

  static YearInReview empty({int year = 2026}) => buildYearInReview(
    year,
    owner: 'u1',
    cards: const [],
    library: const {},
    hiddenRatings: const {},
  );
}

class FakeYearInReview extends Fake implements YearInReviewService {
  @override
  List<int> years;
  int? featuredYear;
  YearInReview Function(int year) review;
  Object? failure;
  final List<int> loaded = [];

  FakeYearInReview({
    this.years = const [2026],
    this.featuredYear,
    YearInReview Function(int year)? review,
  }) : review = review ?? ((year) => YearInReviewFixtures.full(year: year));

  @override
  Future<int?> featured() async => featuredYear;

  @override
  int? get featuredNow => null;

  @override
  Future<YearInReview> load(int year) async {
    loaded.add(year);
    if (failure case final failure?) throw failure;
    return review(year);
  }

  @override
  Future<YearHighlights> shareable(YearInReview review) async {
    if (failure case final failure?) throw failure;
    return review.shareable({for (final s in review.series) s.series.id});
  }
}
