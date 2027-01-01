import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';

import '../../support/activity_fixtures.dart';
import '../../support/statistics_fixtures.dart';

ActivitySeriesCard _read(
  int id,
  int month, {
  int year = 2026,
  int chapters = 10,
  int volumes = 0,
  String? state,
  String contentRating = 'safe',
  bool? isPrivate,
}) => StatisticsFixtures.card(
  id,
  DateTime(year, month, 15, 12),
  chapters: chapters,
  volumes: volumes,
  state: state,
  contentRating: contentRating,
  isPrivate: isPrivate,
);

/// Chapter [from] to [to], or only a new [state].
ActivitySeriesCard _step(
  DateTime at, {
  int from = 0,
  int to = 0,
  String? state,
}) {
  final when = at.toUtc().toIso8601String();
  return ActivityCard.tryParse(
        ActivityFixtures.seriesCard(
          1,
          started: when,
          ended: when,
          rating: null,
          state: state == null ? null : {'from': null, 'to': state},
          progress: from == to
              ? null
              : {
                  'chapter': {'from': from, 'to': to},
                  'volume': null,
                },
        ),
      )!
      as ActivitySeriesCard;
}

LibraryRead _owned(
  String id,
  String title, {
  int rating = 0,
  String genres = '[]',
  String contentRating = 'safe',
}) => (
  series: DbToApiMapper.seriesFromDb(
    StatisticsFixtures.entry(
      id,
      title,
      genres: genres,
      contentRating: contentRating,
    ).series,
  ),
  rating: rating,
);

YearInReview _build(
  List<ActivitySeriesCard> cards, {
  Map<String, LibraryRead> library = const {},
  Set<String> hidden = const {},
}) => buildYearInReview(
  2026,
  owner: 'u1',
  cards: cards,
  library: library,
  hiddenRatings: hidden,
);

List<String> _titles(YearHighlights highlights) => [
  for (final s in highlights.rated) s.series.title,
];

void main() {
  test('totals cover the local year only', () {
    final review = _build([
      _read(1, 1, year: 2027, chapters: 500),
      StatisticsFixtures.card(1, DateTime(2026, 12, 31, 23, 59), chapters: 4),
      StatisticsFixtures.card(2, DateTime(2026), chapters: 3, volumes: 2),
      StatisticsFixtures.card(2, DateTime(2025, 12, 31, 23, 59), chapters: 90),
    ]);
    expect(review.chapters, 7);
    expect(review.volumes, 2);
    expect(review.months.first.month, DateTime(2026));
    expect(review.months, hasLength(12));
  });

  test('a series finished twice counts once', () {
    final review = _build([
      _read(1, 9, state: 'completed', chapters: 0),
      _read(1, 3, state: 'completed'),
      _read(2, 2, state: 'dropped'),
      _read(3, 2, state: 'completed', chapters: 0),
    ]);
    expect(review.finished, 2);
  });

  test('a slip put right after New Year is not in the year', () {
    final slip = _step(DateTime(2026, 12, 30), from: 9, to: 1000);
    final right = _step(DateTime(2027, 1, 2), from: 1000, to: 10);
    expect(_build([right, slip]).chapters, 1);

    final later = _step(DateTime(2027, 1, 5), from: 1000, to: 1020);
    final laterRight = _step(DateTime(2027, 1, 6), from: 1020, to: 1010);
    expect(_build([laterRight, later, slip]).chapters, 991);
  });

  test('starting over much later leaves the year as it was', () {
    final read = _step(DateTime(2026, 11, 5), from: 0, to: 200);
    final again = _step(DateTime(2027, 6, 5), from: 200, to: 1);
    expect(_build([again, read]).chapters, 200);
  });

  test('a finish taken back within days was a slip', () {
    int finished(DateTime next, String state) => _build([
      _step(next, state: state),
      _step(DateTime(2026, 12, 30), state: 'completed'),
    ]).finished;
    expect(finished(DateTime(2027, 1, 1), 'reading'), 0);
    expect(finished(DateTime(2027, 1, 1), 'rereading'), 1);
    expect(finished(DateTime(2027, 1, 20), 'reading'), 1);
  });

  test('best rated are the five highest of what was read that year', () {
    final review = _build(
      [
        for (var id = 1; id <= 7; id++) _read(id, 5, chapters: id),
        _read(8, 5, chapters: 0),
      ],
      library: {
        '1': _owned('1', 'One', rating: 90),
        '2': _owned('2', 'Two', rating: 90),
        '3': _owned('3', 'Three', rating: 100),
        '4': _owned('4', 'Four'),
        '5': _owned('5', 'Five', rating: 40),
        '6': _owned('6', 'Six', rating: 60),
        '7': _owned('7', 'Seven', rating: 50),
        '8': _owned('8', 'Not read', rating: 100),
        '9': _owned('9', 'Not this year', rating: 100),
      },
    );
    expect(_titles(review.highlights), ['Three', 'Two', 'One', 'Six', 'Seven']);
  });

  test('a series finished without progress is one that was read', () {
    final review = _build(
      [_read(1, 5, chapters: 0, state: 'completed')],
      library: {'1': _owned('1', 'One', rating: 80)},
    );
    expect(_titles(review.highlights), ['One']);
    expect(review.isEmpty, isFalse);
  });

  test('genres count series, not chapters', () {
    final review = _build(
      [
        _read(1, 5, chapters: 900),
        _read(1, 6, chapters: 900),
        _read(2, 5),
        _read(3, 5),
      ],
      library: {
        '1': _owned('1', 'One', genres: '["horror","drama"]'),
        '2': _owned('2', 'Two', genres: '["action","drama"]'),
        '3': _owned('3', 'Three', genres: '["action","drama","drama"]'),
      },
    );
    expect(review.highlights.genres, [
      (name: 'drama', count: 3),
      (name: 'action', count: 2),
      (name: 'horror', count: 1),
    ]);
  });

  test('a series no longer in the library still counts in the totals', () {
    final review = _build([_read(1, 5, state: 'completed')]);
    expect(review.chapters, 10);
    expect(review.finished, 1);
    expect(review.highlights.rated, isEmpty);
    expect(review.highlights.genres, isEmpty);
  });

  test('ratings hidden in the settings are left out everywhere', () {
    final review = _build(
      [
        _read(1, 5, contentRating: 'erotica', state: 'completed'),
        // The library knows a stricter rating than the activity log.
        _read(2, 5, state: 'completed'),
        _read(3, 5, chapters: 6),
      ],
      library: {
        '1': _owned('1', 'One', rating: 90, contentRating: 'erotica'),
        '2': _owned('2', 'Two', rating: 90, contentRating: 'Pornographic'),
        '3': _owned('3', 'Three', rating: 50),
      },
      hidden: {'erotica', 'pornographic'},
    );
    expect(review.chapters, 6);
    expect(review.finished, 0);
    expect(_titles(review.highlights), ['Three']);
  });

  group('for others', () {
    final cards = [
      _read(1, 5, isPrivate: true),
      _read(2, 5),
      _read(3, 5, contentRating: 'erotica'),
      _read(4, 5),
      _read(5, 5),
      _read(6, 5),
    ];
    final library = {
      '1': _owned('1', 'Private', rating: 100, genres: '["a"]'),
      '2': _owned('2', 'Made private', rating: 99, genres: '["b"]'),
      '3': _owned('3', 'Erotica', rating: 98, genres: '["c"]'),
      '4': _owned(
        '4',
        'Pornographic',
        rating: 97,
        genres: '["d"]',
        contentRating: 'pornographic',
      ),
      '5': _owned(
        '5',
        'Unknown rating',
        rating: 96,
        genres: '["e"]',
        contentRating: '',
      ),
      '6': _owned(
        '6',
        'Public',
        rating: 10,
        genres: '["f","g","h","i"]',
        contentRating: 'suggestive',
      ),
    };

    test('private and adult series stay out by title and genre', () {
      final shared = _build(
        cards,
        library: library,
      ).shareable({'1', '3', '4', '5', '6'});
      expect(_titles(shared), ['Public']);
      expect([for (final g in shared.genres) g.name], ['f', 'g', 'h']);
    });

    test('they do count in the totals and show to the reader', () {
      final review = _build(cards, library: library);
      expect(review.chapters, 60);
      expect(_titles(review.highlights).first, 'Private');
    });
  });

  test('a year without reading is empty', () {
    expect(_build([_read(1, 5, chapters: 0)]).isEmpty, isTrue);
    expect(_build([]).isEmpty, isTrue);
  });
}
