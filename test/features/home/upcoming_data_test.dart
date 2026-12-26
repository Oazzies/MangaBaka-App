import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

import 'upcoming_fakes.dart';

void main() {
  test('print and digital of one volume are one release, print first', () {
    final data = UpcomingData(
      works: [
        work(1, series: 7, medium: 'digital'),
        work(2, series: 7),
        work(3, series: 7, volume: '2'),
      ],
    );
    expect(data.releases, hasLength(2));
    expect(data.releases.first.formats, ['paperback', 'digital']);
    expect(data.releases.first.work.id, 'w2');
  });

  test('days run in order with the undated last, popular series first', () {
    final data = UpcomingData(
      works: [
        work(1, day: '2099-02-01'),
        work(2, day: ''),
        work(3, day: '2099-01-01'),
        work(4, day: '2099-01-01'),
      ],
      series: {'3': seriesInfo(3, rank: 900), '4': seriesInfo(4, rank: 5)},
    );
    final days = data.byDay(data.releases);
    expect(days.map((d) => d.day), [DateTime(2099), DateTime(2099, 2), null]);
    expect(days.first.releases.map((r) => r.work.seriesId), [4, 3]);
  });

  test('the lean series row reads cover, rating and rank', () {
    final s = UpcomingSeries.fromJson({
      'id': 987654,
      'type': 'Manga',
      'content_rating': 'Safe',
      'titles': [
        {'language': 'ja', 'title': '原題', 'is_primary': true},
        {'language': 'en', 'title': 'English', 'is_primary': true},
      ],
      'cover': {'x250': 'https://cdn.example/a.jpg'},
      'popularity': {
        'global': {'current': 42},
      },
    });
    expect(
      (s.id, s.type, s.contentRating, s.title, s.popularityRank),
      ('987654', 'manga', 'safe', 'English', 42),
    );
    expect(s.coverUrl, 'https://cdn.example/a.jpg');
  });

  test('a work reads its format, edition, publisher and ISBN', () {
    final w = SeriesWork.fromJson({
      'id': 'a',
      'collections': [
        {
          'title': 'T',
          'medium': 'Paperback',
          'edition': {'name': 'Deluxe'},
          'publisher': {'name': 'Viz'},
        },
      ],
    });
    expect((w.medium, w.edition, w.publisher), ('paperback', 'Deluxe', 'Viz'));
  });
}
