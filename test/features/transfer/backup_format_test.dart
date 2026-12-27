import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/services/backup_format.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';

import 'support/fake_account.dart';

void main() {
  final account = FakeAccount(
    entries: {
      1: {
        'state': 'completed',
        'progress_chapter': 10.5,
        'progress_volume': 2,
        'rating': 87,
        'number_of_rereads': 1,
        'start_date': '2024-01-02',
        'finish_date': '2024-02-03',
        'note': '  spaced\n"quoted" ',
        'read_link': 'https://example.org/1',
        'is_private': true,
        'priority': 30,
        'list_ids': [4],
      },
      2: {'state': 'considering'},
    },
    lists: {4: 'Ünïcode', 5: 'Empty'},
  );

  test('reads back exactly what was written', () async {
    final snapshot = await account.reader.read();
    final again = BackupFormat.read(
      BackupFormat.write(snapshot, at: DateTime.utc(2026)),
    );

    expect(again.lists, snapshot.lists);
    expect(again.entries.keys, snapshot.entries.keys);
    for (final entry in snapshot.entries.values) {
      expect(again[entry.seriesId]!.sameContent(entry), isTrue);
    }
  });

  test('names every key the website expects and no other', () async {
    final json =
        jsonDecode(
              BackupFormat.write(
                await account.reader.read(),
                at: DateTime.utc(2026),
              ),
            )
            as Map<String, dynamic>;
    expect(json.keys, {'schema_version', 'exported_at', 'lists', 'entries'});
    final entry = (json['entries'] as List).first as Map<String, dynamic>;
    expect(entry.keys, {'entry', 'source', 'titles', 'lists'});
    expect((entry['entry'] as Map).keys, {
      for (final f in EntryField.values) f.apiName,
      'imported_at',
      'created_at',
      'updated_at',
    });
  });

  test('can be imported like any other file', () async {
    final file = ImportReader.text(
      BackupFormat.write(await account.reader.read(), at: DateTime.utc(2026)),
    );
    expect(file.entries, hasLength(2));
    expect(file.entries.first.seriesId, 1);
    expect(file.entries.first.values.chapter, 10.5);
    expect(file.entries.first.lists, ['Ünïcode']);
  });

  test('leaves out what a filter drops', () async {
    final text = BackupFormat.write(
      await account.reader.read(),
      at: DateTime.utc(2026),
      where: (e) => e.values.state == 'considering',
    );
    expect(BackupFormat.read(text).entries.keys, [2]);
  });
}
