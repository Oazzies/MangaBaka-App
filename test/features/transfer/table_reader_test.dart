import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_reader.dart';

void main() {
  test('carries every field of a CSV over', () {
    final table = TableReader.csv(
      'title,mal id,status,score,chapters,volumes,started,finished,rereads,'
      'notes,private,priority,collections,read link\n'
      '"Berserk, Deluxe",2,On-Hold,8.5,364.5,41,2020-01-02,13/02/2021,1,'
      '"good, very",yes,High,Dark|Favourites,https://example.com/b\n',
    );
    expect(TableReader.entries(table), [
      ImportEntry(
        'Berserk, Deluxe',
        ids: const {TrackerSite.myAnimeList: '2'},
        values: EntryValues.fromApi(const {
          'state': 'paused',
          'rating': 85,
          'progress_chapter': 364.5,
          'progress_volume': 41,
          'start_date': '2020-01-02',
          'finish_date': '2021-02-13',
          'number_of_rereads': 1,
          'note': 'good, very',
          'is_private': true,
          'priority': 30,
          'read_link': 'https://example.com/b',
        }),
        lists: const ['Dark', 'Favourites'],
        ratingStep: 10,
      ),
    ]);
  });

  test('the rating scale can be corrected', () {
    final table = TableReader.csv('title,rating\nA,4\nB,5');
    expect(TableReader.entries(table).last.values.rating, 100);
    final outOfTen = TableReader.entries(table.withRatingScale(10));
    expect(outOfTen.last.values.rating, 50);
    expect(outOfTen.last.ratingStep, 10);
  });

  test('without a header the first column is the title and no row is lost', () {
    final table = TableReader.csv('Frieren,x\nBerserk,y');
    expect(TableReader.entries(table).map((e) => e.title), [
      'Frieren',
      'Berserk',
    ]);
  });

  test('JSON: strings, objects and a wrapped list', () {
    expect(
      TableReader.entries(
        TableReader.json('["Frieren", "Berserk"]'),
      ).map((e) => e.title),
      ['Frieren', 'Berserk'],
    );
    final wrapped = TableReader.json(
      '{"list": [{"title": "Frieren", "status": "current"},'
      ' {"title": "Berserk", "status": "COMPLETED", "chapter": 3}, {"no": 1}]}',
    );
    final entries = TableReader.entries(wrapped);
    expect(entries.map((e) => (e.title, e.state, e.values.chapter)), [
      ('Frieren', 'reading', null),
      ('Berserk', 'completed', 3),
    ]);
  });

  test('a file that says nothing about which series asks for a column', () {
    final table = TableReader.json('[{"foo": "Frieren", "status": "Reading"}]');
    expect(table.isUsable, isFalse);
    expect(TableReader.entries(table), isEmpty);
    final fixed = table.assign(0, TableField.title);
    expect(TableReader.entries(fixed).single.title, 'Frieren');
  });

  test('broken JSON is refused', () {
    expect(() => TableReader.json('["A", '), throwsA(isA<TransferException>()));
  });
}
