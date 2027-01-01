import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';
import 'package:mangabaka_app/features/transfer/services/readers/proto_fields.dart';

Uint8List _bytes(List<int> data) => Uint8List.fromList(data);

void main() {
  group('detect', () {
    test(
      'a plain list stays plain, even with commas or brackets in titles',
      () {
        for (final text in [
          'Frieren\nBerserk',
          'Oshi no Ko, Vol. 1\nBerserk',
          '[Oshi no Ko]\nBerserk',
          '',
        ]) {
          expect(ImportReader.detect(text), ImportFormat.plain, reason: text);
        }
      },
    );

    test('recognises every structured format by its content', () {
      const samples = {
        '<?xml?><myanimelist><manga></manga></myanimelist>':
            ImportFormat.myAnimeList,
        '["A", "B"]': ImportFormat.table,
        'title,status\nA,Reading': ImportFormat.table,
        'title;status\nA;Reading': ImportFormat.table,
        'hid,title,type\n1,A,Reading': ImportFormat.comick,
        '{"schema_version": 2, "entries": []}': ImportFormat.mangaBaka,
        '[{"entry": {"state": "reading"}, "titles": {"primary": "A"}}]':
            ImportFormat.mangaBaka,
        '[{"id": 123, "title": "A", "volume": 1, "chapter": 2, "rating": null}]':
            ImportFormat.mangaUpdates,
        '[{"id": 1, "title": "A", "status": "Reading"}]': ImportFormat.table,
      };
      for (final MapEntry(key: text, value: format) in samples.entries) {
        expect(ImportReader.detect(text), format, reason: text);
      }
    });
  });

  test('a plain list loses its bullets, blanks and repeats', () {
    final file = ImportReader.text(
      '1. Frieren\r\n- One Piece\n\n* Berserk\n2) frieren\n  Monster  \n',
    );
    expect(file.entries.map((e) => e.title), [
      'Frieren',
      'One Piece',
      'Berserk',
      'Monster',
    ]);
  });

  group('a series listed twice', () {
    ImportEntry only(String csv) => ImportReader.text(csv).entries.single;

    test('goes as far as the furthest row, in either order', () {
      for (final rows in [
        'Frieren,3,12,dropped\nFrieren,120,1,reading',
        'Frieren,120,1,reading\nfrieren,3,12,dropped',
      ]) {
        final entry = only('title,chapter,volume,status\n$rows\n');
        expect(entry.values.chapter, 120);
        expect(entry.values.volume, 12);
        expect(entry.state, 'reading');
      }
    });

    test('is on all its lists and keeps what only one row says', () {
      final entry = only(
        'title,chapter,rating,note,status,lists\n'
        'A,3,80,good,paused,"Cozy, Shared"\n'
        'A,9,,,,"Shared, New"\n',
      );
      expect(entry.lists, ['Cozy', 'Shared', 'New']);
      expect(entry.values.chapter, 9);
      expect(entry.values.rating, 80);
      expect(entry.values.note, 'good');
      expect(entry.state, 'paused');
    });

    test('stays completed when only the other row has a chapter', () {
      for (final rows in [
        'A,,completed\nA,50,reading',
        'A,50,reading\nA,,completed',
      ]) {
        final entry = only('title,chapter,status\n$rows\n');
        expect((entry.state, entry.values.chapter), ('completed', 50));
      }
    });

    test('follows the first row when both are as far', () {
      for (final other in ['dropped', 'completed']) {
        final entry = only(
          'title,chapter,rating,status\nA,5,80,paused\nA,5,40,$other\n',
        );
        expect((entry.state, entry.values.rating), ('paused', 80));
      }
    });

    test('goes as far as its furthest copy in a Mihon backup', () {
      final backup = ProtoWriter();
      for (final chapter in [3.0, 120.0]) {
        final read = ProtoWriter()
          ..string(1, '/c')
          ..varint(4, 1)
          ..float(9, chapter);
        final manga = ProtoWriter()
          ..string(2, '/m')
          ..string(3, 'Frieren')
          ..bytes(16, read.take());
        backup.bytes(1, manga.take());
      }
      final file = ImportReader.bytes(backup.take());
      expect(file.entries.single.values.chapter, 120);
    });
  });

  test('a long list is never cut short', () {
    final text = List.generate(3000, (i) => 'Title $i').join('\n');
    expect(ImportReader.text(text).entries, hasLength(3000));
  });

  test('a manga and its novel share a title and both stay', () {
    final file = ImportReader.text(
      '{"entries": ['
      '{"titles": {"primary": "A"}, "entry": {}, "source": {"mangabaka": 1}},'
      '{"titles": {"primary": "A"}, "entry": {}, "source": {"mangabaka": 2}},'
      '{"titles": {"primary": "A"}, "entry": {}, "source": {"mangabaka": 2}}]}',
    );
    expect(file.entries.map((e) => e.seriesId), [1, 2]);
  });

  test('a gzipped export is unwrapped', () {
    const xml =
        '<myanimelist><manga><manga_title>A</manga_title></manga></myanimelist>';
    final file = ImportReader.bytes(_bytes(gzip.encode(utf8.encode(xml))));
    expect(file.format, ImportFormat.myAnimeList);
    expect(file.entries.single.title, 'A');
  });

  test('a small backup that is valid text is still a backup', () {
    final manga = ProtoWriter()
      ..string(2, '/m')
      ..string(3, 'Monster');
    final backup = ProtoWriter()..bytes(1, manga.take());
    final file = ImportReader.bytes(backup.take());
    expect(file.format, ImportFormat.mihon);
    expect(file.entries.single.title, 'Monster');
  });

  test('a stray control character does not cost a text list its titles', () {
    final file = ImportReader.bytes(
      _bytes(utf8.encode('Fri\x02eren\nBerserk')),
    );
    expect(file.format, ImportFormat.plain);
    expect(file.entries, hasLength(2));
  });

  test('unreadable binary is refused rather than imported as junk', () {
    expect(
      () => ImportReader.bytes(_bytes([0xff, 0xfe, 0x00, 0x01, 0x02])),
      throwsA(isA<TransferException>()),
    );
  });

  test('a gzip that inflates past the limit is refused', () {
    final bomb = gzip.encode(Uint8List(ImportReader.maxBytes + 1024));
    expect(
      () => ImportReader.bytes(_bytes(bomb)),
      throwsA(isA<TransferException>()),
    );
  });
}
