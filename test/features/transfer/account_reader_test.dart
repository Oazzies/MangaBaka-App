import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/transfer/services/account_reader.dart';

import 'support/fake_account.dart';

void main() {
  AccountReader serving(List<LibraryChangesPage> pages) {
    var i = 0;
    return AccountReader((_) async => pages[i++]);
  }

  Map<String, dynamic> item(
    String type,
    Map<String, Object?>? current, [
    String action = 'update',
  ]) => {'type': type, 'action': action, 'current': current};

  test('reads every page', () async {
    final account = FakeAccount(
      entries: {
        for (var id = 1; id <= 5; id++)
          id: {
            'progress_chapter': id * 10,
            'list_ids': [3],
          },
      },
      lists: {3: 'Cozy'},
    );

    final snapshot = await account.reader.read();

    expect(snapshot.entries.keys, [1, 2, 3, 4, 5]);
    expect(snapshot[5]!.values.chapter, 50);
    expect(snapshot[5]!.listIds, {3});
    expect(snapshot.listNamed(' cozy '), 3);
  });

  test('applies deletes of a later page', () async {
    final snapshot = await serving([
      LibraryChangesPage(
        items: [
          item('list', {'id': 1, 'name': 'A'}),
          item('entry', {
            'series_id': 7,
            'state': 'reading',
            'list_ids': [1],
          }),
        ],
        cursor: 'a',
        more: true,
      ),
      LibraryChangesPage(
        items: [
          item('list', {'id': 1, 'name': 'A'}, 'delete'),
          item('entry', {'series_id': 7}, 'delete'),
        ],
        cursor: 'b',
      ),
    ]).read();

    expect(snapshot.entries, isEmpty);
    expect(snapshot.lists, isEmpty);
  });

  final broken = {
    'a refused cursor': [const LibraryChangesPage(rejected: true)],
    'a missing cursor': [const LibraryChangesPage(more: true)],
    'an entry without content': [
      LibraryChangesPage(items: [item('entry', null)]),
    ],
    'an entry without its lists': [
      LibraryChangesPage(
        items: [
          item('entry', {'series_id': 1, 'state': 'reading'}),
        ],
      ),
    ],
    'a status this app does not know': [
      LibraryChangesPage(
        items: [
          item('entry', {
            'series_id': 1,
            'state': 'napping',
            'list_ids': <int>[],
          }),
        ],
      ),
    ],
  };
  broken.forEach((name, pages) {
    test('gives nothing instead of a part on $name', () {
      expect(serving(pages).read(), throwsA(isA<ParseException>()));
    });
  });
}
