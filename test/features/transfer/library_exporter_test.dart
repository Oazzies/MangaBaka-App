import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/services/library_exporter.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';

import 'support/fake_account.dart';

void main() {
  final account = FakeAccount(
    entries: {
      1: {
        'state': 'rereading',
        'progress_chapter': 10.5,
        'progress_volume': 2,
        'rating': 87,
        'number_of_rereads': 1,
        'start_date': '2024-01-02',
        'finish_date': '2024-02-03',
        'note': 'a "note", with ]]> and\na line',
        'read_link': 'https://example.org/1',
        'is_private': true,
        'priority': 30,
        'list_ids': [4, 5],
      },
      2: {'state': 'considering', 'rating': 3},
      3: {'state': 'paused'},
    },
    lists: {4: 'One', 5: 'Two'},
  );
  final series = {
    1: Series.fromJson({
      'id': 1,
      'title': 'Ange & Démon <3',
      'source': {
        'my_anime_list': {'id': 11},
        'anilist': {'id': 21},
        'manga_updates': {'id': 'abc'},
      },
    }),
    2: Series.fromJson({
      'id': 2,
      'title': 'Second',
      'source': {
        'my_anime_list': {'id': 12},
      },
    }),
    3: Series.fromJson({'id': 3, 'title': 'Nowhere else'}),
  };

  Future<LibraryExport> export(ExportFormat format, {String? state}) async =>
      LibraryExporter.build(
        format,
        await account.reader.read(),
        series: series,
        at: DateTime.utc(2026, 12, 26),
        where: state == null ? null : (e) => e.values.state == state,
      );

  test('a CSV reads back with every field', () async {
    final out = await export(ExportFormat.csv);
    final back = ImportReader.text(out.text).entries;
    final original = await account.reader.read();

    expect(out.count, 3);
    expect(back, hasLength(3));
    final first = back.first;
    expect(first.title, 'Ange & Démon <3');
    expect(first.seriesId, 1);
    expect(first.ids[TrackerSite.mangaUpdates], 'abc');
    expect(first.values, original[1]!.values);
    expect(first.lists, ['One', 'Two']);
  });

  test('a CSV keeps list names with separators whole', () async {
    final lists = account.lists;
    final on = account.entries[1]!['list_ids'];
    addTearDown(() {
      account
        ..lists = lists
        ..entries[1]!['list_ids'] = on;
    });
    for (final names in [
      ['Action, Romance'],
      ['A|B'],
      [r'Back\', 'A|B', 'One, two'],
    ]) {
      account
        ..lists = {for (final (i, name) in names.indexed) i + 1: name}
        ..entries[1]!['list_ids'] = [
          for (var i = 0; i < names.length; i++) i + 1,
        ];
      final out = await export(ExportFormat.csv);
      expect(ImportReader.text(out.text).entries.first.lists, names);
    }
  });

  test('a MyAnimeList file holds what MyAnimeList can', () async {
    final out = await export(ExportFormat.myAnimeList);
    expect(out.count, 2);
    expect(out.leftOut, ['Nowhere else']);

    final back = ImportReader.text(out.text);
    expect(back.format, ImportFormat.myAnimeList);
    final [first, second] = back.entries;
    expect(first.ids, {TrackerSite.myAnimeList: '11'});
    expect(first.title, 'Ange & Démon <3');
    expect(first.values.state, 'rereading');
    expect(first.values.chapter, 10);
    expect(first.values.rating, 90);
    expect(first.values.startDate, '2024-01-02');
    expect(first.values.note, 'a "note", with ]] > and\na line');
    expect(first.values.priority, 30);
    expect(first.lists, ['One', 'Two']);
    expect(second.values.state, 'plan_to_read');
    expect(second.values.rating, 10);
    expect(second.values[EntryField.startDate], isNull);
  });

  test('only what was asked for', () async {
    for (final format in ExportFormat.values) {
      expect((await export(format, state: 'considering')).count, 1);
    }
    expect((await export(ExportFormat.plain)).text.split('\n'), hasLength(3));
  });

  test('names the file after the day', () {
    expect(
      LibraryExporter.fileName(ExportFormat.csv, DateTime(2026, 1, 2)),
      'mangabaka-library-2026-01-02.csv',
    );
  });
}
