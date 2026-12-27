import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/tracker_files.dart';

void main() {
  group('MyAnimeList', () {
    String xml(String fields) =>
        '<myanimelist><myinfo></myinfo><manga>$fields</manga></myanimelist>';

    test('carries the whole entry over', () {
      final entries = TrackerFiles.myAnimeList(
        xml('''
<manga_mangadb_id>2</manga_mangadb_id>
<manga_title><![CDATA[Berserk & Co]]></manga_title>
<my_read_volumes>41</my_read_volumes>
<my_read_chapters>364</my_read_chapters>
<my_start_date>2020-05-00</my_start_date>
<my_finish_date>0000-00-00</my_finish_date>
<my_score>9</my_score>
<my_status>Reading</my_status>
<my_comments><![CDATA[so good]]></my_comments>
<my_times_read>1</my_times_read>
<my_tags><![CDATA[dark, seinen]]></my_tags>
<my_priority>High</my_priority>
<my_rereading>NO</my_rereading>'''),
      );
      expect(entries, [
        ImportEntry(
          'Berserk & Co',
          ids: const {TrackerSite.myAnimeList: '2'},
          values: EntryValues.fromApi(const {
            'state': 'reading',
            'progress_chapter': 364,
            'progress_volume': 41,
            'rating': 90,
            'start_date': '2020-05-01',
            'note': 'so good',
            'number_of_rereads': 1,
            'priority': 30,
          }),
          lists: const ['dark', 'seinen'],
          ratingStep: 10,
        ),
      ]);
    });

    test('the default priority and an unset score are nothing recorded', () {
      final entry = TrackerFiles.myAnimeList(
        xml(
          '<manga_title>A &amp; B</manga_title><my_score>0</my_score>'
          '<my_priority>LOW</my_priority><my_status>On-Hold</my_status>',
        ),
      ).single;
      expect(entry.title, 'A & B');
      expect(entry.values, EntryValues.fromApi(const {'state': 'paused'}));
    });

    test('a date left empty or cut short is no date', () {
      final entry = TrackerFiles.myAnimeList(
        xml(
          '<manga_title>A</manga_title><my_start_date></my_start_date>'
          '<my_finish_date>20</my_finish_date><my_status>Reading</my_status>',
        ),
      ).single;
      expect(entry.values, EntryValues.fromApi(const {'state': 'reading'}));
    });

    test('a series being read again is rereading', () {
      final entry = TrackerFiles.myAnimeList(
        xml(
          '<manga_title>A</manga_title><my_status>Reading</my_status>'
          '<my_rereading>YES</my_rereading>',
        ),
      ).single;
      expect(entry.state, 'rereading');
    });
  });

  group('MangaUpdates', () {
    final id = int.parse('njeqwry', radix: 36);

    test('reads the code from the number and the status from the name', () {
      expect(
        TrackerFiles.mangaUpdates(
          '[{"id": $id, "title": "Berserk", "volume": 41, "chapter": 364, "rating": 8.5}]',
          fileName: 'user_list_id2_complete.json',
        ),
        [
          ImportEntry(
            'Berserk',
            ids: const {TrackerSite.mangaUpdates: 'njeqwry'},
            values: EntryValues.fromApi(const {
              'state': 'completed',
              'progress_chapter': 364,
              'progress_volume': 41,
              'rating': 85,
            }),
          ),
        ],
      );
    });

    test('a file name without a list leaves the status open', () {
      final entry = TrackerFiles.mangaUpdates(
        '[{"id": 1, "title": "Berserk"}]',
        fileName: 'export.json',
      ).single;
      expect(entry.state, isNull);
    });
  });

  group('MangaBaka', () {
    test('version 2 carries ids, every field and the names of the lists', () {
      final entries = TrackerFiles.mangaBaka('''
{"schema_version": 2, "exported_at": "2026-12-26T00:00:00.000Z",
 "lists": [{"id": 7, "name": "Favourites"}],
 "entries": [{
   "entry": {"state": "completed", "progress_chapter": 364, "rating": 93,
     "start_date": "2020-01-02T00:00:00.000Z", "note": null, "priority": 20,
     "is_private": false, "imported_at": null, "created_at": null, "updated_at": null},
   "source": {"mangabaka": 1692, "anilist": 30002},
   "titles": {"primary": "Berserk", "native": null, "romanized": null},
   "lists": [7, 8]}]}''');
      expect(entries, [
        ImportEntry(
          'Berserk',
          seriesId: 1692,
          ids: const {TrackerSite.aniList: '30002'},
          values: EntryValues.fromApi(const {
            'state': 'completed',
            'progress_chapter': 364,
            'rating': 93,
            'start_date': '2020-01-02',
            'priority': 20,
            'is_private': false,
          }),
          lists: const ['Favourites'],
        ),
      ]);
    });

    test('version 1 names its lists directly', () {
      final entry = TrackerFiles.mangaBaka(
        '[{"entry": {"state": "reading"}, "source": {"mangabaka": "5"},'
        ' "titles": {"primary": null, "romanized": "Monster"}, "lists": ["Top"]}]',
      ).single;
      expect(
        (entry.title, entry.seriesId, entry.state),
        ('Monster', 5, 'reading'),
      );
      expect(entry.lists, ['Top']);
    });

    test('an export of an older version of this app keeps its id', () {
      final entry = TrackerFiles.mangaBaka(
        '{"schema_version": 1, "entries": [{"id": "1692", "titles": {"primary": "Berserk"},'
        ' "entry": {"state": "paused", "progress_volume": 3}}]}',
      ).single;
      expect(
        (entry.seriesId, entry.state, entry.values.volume),
        (1692, 'paused', 3),
      );
    });
  });

  test('ComicK gives the tracker links and a score out of ten', () {
    expect(
      TrackerFiles.comick(
        'hid,title,type,rating,read,anilist,mal,mangaupdates\n'
        'aB1,"Berserk, the",Plan to Read,8.5,12,https://anilist.co/manga/30002,'
        'https://myanimelist.net/manga/2,https://www.mangaupdates.com/series/njeqwry\n',
      ),
      [
        ImportEntry(
          'Berserk, the',
          ids: const {
            TrackerSite.aniList: '30002',
            TrackerSite.myAnimeList: '2',
            TrackerSite.mangaUpdates: 'njeqwry',
          },
          values: EntryValues.fromApi(const {
            'state': 'plan_to_read',
            'progress_chapter': 12,
            'rating': 85,
          }),
        ),
      ],
    );
  });

  test('a cut off file is refused rather than read halfway', () {
    expect(
      () => TrackerFiles.mangaBaka('{"entries": [{"entry"'),
      throwsA(isA<TransferException>()),
    );
  });
}
