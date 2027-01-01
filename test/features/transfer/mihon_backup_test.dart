import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/mihon_backup.dart';
import 'package:mangabaka_app/features/transfer/services/readers/proto_fields.dart';

Uint8List _track(
  int site,
  int id, {
  int? status,
  double score = 0,
  double chapter = 0,
  int? start,
  int? finish,
}) {
  final out = ProtoWriter()
    ..varint(1, site)
    ..varint(2, 0)
    ..float(6, chapter)
    ..float(8, score)
    ..varint(100, id);
  if (status != null) out.varint(9, status);
  if (start != null) out.varint(10, start);
  if (finish != null) out.varint(11, finish);
  return out.take();
}

Uint8List _manga(
  String title, {
  bool? favorite,
  List<Uint8List> tracks = const [],
  List<(double, bool)> chapters = const [],
  List<int> categories = const [],
}) {
  final out = ProtoWriter()
    ..varint(1, 2499283573021220)
    ..string(2, '/manga/x')
    ..string(3, title);
  for (final (number, read) in chapters) {
    final chapter = ProtoWriter()
      ..string(1, '/c')
      ..varint(4, read ? 1 : 0)
      ..float(9, number);
    out.bytes(16, chapter.take());
  }
  for (final c in categories) {
    out.varint(17, c);
  }
  for (final t in tracks) {
    out.bytes(18, t);
  }
  if (favorite != null) out.varint(100, favorite ? 1 : 0);
  return out.take();
}

Uint8List _backup(List<Uint8List> manga) {
  final out = ProtoWriter();
  for (final m in manga) {
    out.bytes(1, m);
  }
  out
    ..bytes(
      2,
      (ProtoWriter()
            ..string(1, 'Cosy')
            ..varint(2, 3))
          .take(),
    )
    ..string(101, 'a source this reader knows nothing about');
  return out.take();
}

void main() {
  test('reads the library, its trackers and its categories', () {
    final backup = MihonBackup.tryParse(
      _backup([
        _manga(
          'Berserk 日本',
          tracks: [
            _track(1, 2, status: 6, score: 9),
            _track(2, 30002, status: 1, score: 93, chapter: 100),
          ],
          chapters: [(1, true), (120.5, true), (121, false)],
          categories: [3],
        ),
        _manga('Only looked at', favorite: false),
        _manga('No tracker'),
      ]),
    )!;
    expect(backup.entries, [
      ImportEntry(
        'Berserk 日本',
        ids: const {TrackerSite.myAnimeList: '2', TrackerSite.aniList: '30002'},
        // AniList comes before MyAnimeList, and the highest chapter counts.
        values: EntryValues.fromApi(const {
          'state': 'reading',
          'rating': 93,
          'progress_chapter': 120.5,
        }),
        lists: const ['Cosy'],
      ),
      const ImportEntry('No tracker'),
    ]);
  });

  test('statuses follow the numbers of each tracker', () {
    String? state(int site, int status) => MihonBackup.tryParse(
      _backup([
        _manga('A', tracks: [_track(site, 5, status: status)]),
      ]),
    )!.entries.single.state;
    expect(state(1, 6), 'plan_to_read');
    expect(state(2, 6), 'rereading');
    expect(state(2, 5), 'plan_to_read');
    expect(state(7, 1), 'plan_to_read');
    expect(state(7, 4), 'paused');
    expect(state(11, 7), 'considering');
  });

  test('a low Kitsu score could be on either scale and is left out', () {
    int? rating(double score) => MihonBackup.tryParse(
      _backup([
        _manga('A', tracks: [_track(3, 5, status: 1, score: score)]),
      ]),
    )!.entries.single.values.rating;
    expect(rating(8), isNull);
    expect(rating(17), 85);
  });

  test('a date the calendar has no room for is no date', () {
    final entries = MihonBackup.tryParse(
      _backup([
        _manga(
          'A',
          tracks: [
            _track(
              2,
              5,
              start: DateTime(2020, 5, 4).millisecondsSinceEpoch,
              finish: 1 << 62,
            ),
          ],
        ),
        _manga('B', tracks: [_track(2, 6, start: 8640000000000001)]),
        _manga('C', tracks: [_track(2, 7, start: 253402300800000 * 2)]),
      ]),
    )!.entries;
    expect(entries.map((e) => e.title), ['A', 'B', 'C']);
    expect(entries[0].values.startDate, '2020-05-04');
    expect(entries[0].values.finishDate, isNull);
    expect(entries[1].values.startDate, isNull);
    expect(entries[2].values.startDate, isNull);
  });

  test('adds tracking and hands back every other byte as it was', () {
    final untouched = _manga('Unknown');
    final linked = _manga('Linked', tracks: [_track(11, 9, status: 1)]);
    final known = _manga('Known', tracks: [_track(2, 30002, status: 1)]);
    final data = _backup([untouched, linked, known]);
    final backup = MihonBackup.tryParse(data)!;
    expect(backup.linkedCount, 1);

    final out = backup.withTracking(
      (entry) => entry.title == 'Unknown'
          ? null
          : MihonLink(
              seriesId: 1692,
              title: 'Berserk',
              values: EntryValues.fromApi(const {
                'state': 'paused',
                'progress_chapter': 12.5,
                'rating': 80,
              }),
            ),
    );

    final before = Proto.read(data);
    final after = Proto.read(out);
    expect(after, hasLength(before.length));
    expect(after[0].bytes, untouched);
    expect(after[1].bytes, linked);
    expect(after[3].bytes, before[3].bytes);
    expect(after[4].bytes, before[4].bytes);
    expect(after[2].bytes!.sublist(0, known.length), known);

    final added = Proto.read(after[2].bytes!).where((f) => f.number == 18).last;
    final track = {for (final f in Proto.read(added.bytes!)) f.number: f};
    expect(track[1]!.varint, 11);
    expect(track[2]!.varint, 0);
    expect(track[6]!.float, 12.5);
    expect(track[8]!.float, 80);
    expect(track[9]!.varint, 3);
    expect(track[100]!.varint, 1692);

    final again = MihonBackup.tryParse(out)!;
    expect(again.linkedCount, 2);
    expect(again.entries.last.seriesId, 1692);
  });

  test('without a match the file comes back identical', () {
    final data = _backup([_manga('A'), _manga('B')]);
    expect(MihonBackup.tryParse(data)!.withTracking((_) => null), data);
  });

  test('other binary files are no backup', () {
    expect(
      MihonBackup.tryParse(Uint8List.fromList([0xff, 0x00, 0x12])),
      isNull,
    );
    expect(MihonBackup.tryParse(utf8.encode('hello there')), isNull);
  });
}
