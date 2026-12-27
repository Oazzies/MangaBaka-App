import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

void main() {
  test('reads an id from a link to any known tracker', () {
    expect(
      TableValues.idsIn(
        'https://anilist.co/manga/30002/Berserk, https://myanimelist.net/manga/2 '
        'https://www.mangaupdates.com/series/njeqwry/berserk '
        'https://kitsu.app/manga/8 https://www.anime-planet.com/manga/berserk',
      ),
      {
        TrackerSite.aniList: '30002',
        TrackerSite.myAnimeList: '2',
        TrackerSite.mangaUpdates: 'njeqwry',
        TrackerSite.kitsu: '8',
        TrackerSite.animePlanet: 'berserk',
      },
    );
    expect(TableValues.idsIn('https://example.com/manga/2'), isEmpty);
  });

  test('an old MangaUpdates link is not mistaken for a series code', () {
    expect(
      TableValues.idsIn('https://www.mangaupdates.com/series.html?id=88'),
      isEmpty,
    );
  });

  test('ids are taken bare or from a link', () {
    expect(TableValues.siteId(TrackerSite.myAnimeList, '2'), '2');
    expect(
      TableValues.siteId(
        TrackerSite.myAnimeList,
        'https://myanimelist.net/manga/2',
      ),
      '2',
    );
    expect(TableValues.siteId(TrackerSite.myAnimeList, 'Berserk'), isNull);
    expect(TableValues.mangaBakaId('1692'), 1692);
    expect(TableValues.mangaBakaId('https://mangabaka.org/1692/berserk'), 1692);
    expect(TableValues.mangaBakaId('-1'), isNull);
  });

  test('the long MangaUpdates number is the code in base 36', () {
    expect(TableValues.mangaUpdatesCode('njeqwry'), 'njeqwry');
    expect(
      TableValues.mangaUpdatesCode('${int.parse('njeqwry', radix: 36)}'),
      'njeqwry',
    );
  });

  test('dates in the ways people write them', () {
    expect(TableValues.day('2024-3-4'), '2024-03-04');
    expect(TableValues.day('2024-03-04T10:00:00Z'), '2024-03-04');
    expect(TableValues.day('04/03/2024'), '2024-03-04');
    expect(TableValues.day('03/04/2024', monthFirst: true), '2024-03-04');
    expect(TableValues.day('1709510400'), '2024-03-04');
    expect(TableValues.day('1709510400000'), '2024-03-04');
    expect(TableValues.day('last spring'), isNull);
  });

  test('a day above 12 shows which way round the dates are', () {
    expect(TableValues.isMonthFirst(['03/04/2024', '03/25/2024']), isTrue);
    expect(TableValues.isMonthFirst(['03/04/2024', '25/03/2024']), isFalse);
    expect(TableValues.isMonthFirst(['03/04/2024']), isFalse);
  });

  test('guesses the scale of a rating from its highest value', () {
    expect(TableValues.guessScale(['3', '4.5']), 5);
    expect(TableValues.guessScale(['3', '9']), 10);
    expect(TableValues.guessScale(['3', '85']), 100);
    expect(TableValues.guessScale([]), 100);
  });
}
