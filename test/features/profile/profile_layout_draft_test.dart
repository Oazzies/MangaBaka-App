import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_draft.dart';

import '../../support/profile_catalog_fixtures.dart';

final _catalog = [
  for (final t in ProfileCatalogFixtures.catalog())
    ProfileBlockType.tryParse(t)!,
];

ProfileBlockType _type(String key) => _catalog.firstWhere((t) => t.key == key);

List<Map<String, dynamic>> _saved() => [
  {
    'id': '11111111-1111-4111-8111-111111111111',
    'key': 'library_row',
    'version': 2,
    'config': {
      'sort_by': 'updated_at_desc',
      'future_field': {'a': 1},
    },
  },
  {'id': '22222222-2222-4222-8222-222222222222', 'keep': true},
  {
    'id': '33333333-3333-4333-8333-333333333333',
    'key': 'poll',
    'version': 1,
    'config': {'question': 'Best?'},
  },
  {
    'id': '44444444-4444-4444-8444-444444444444',
    'key': 'split',
    'version': 1,
    'config': {
      'columns': [
        {'id': '55555555-5555-4555-8555-555555555555', 'keep': true},
        null,
      ],
    },
  },
];

void main() {
  test('an untouched layout goes back exactly as read', () {
    final draft = ProfileLayoutDraft(_saved());
    expect(draft.changed, isFalse);
    expect(draft.toJson(), _saved());
  });

  test('kept and unknown blocks are not editable, and keep their place', () {
    final items = ProfileLayoutDraft(_saved()).items;
    expect(items[0].typeIn(_catalog)?.key, 'library_row');
    expect(items[1].kept, isTrue);
    expect(items[1].typeIn(_catalog), isNull);
    expect(items[2].typeIn(_catalog), isNull);
    expect(items[3].columns.first?.kept, isTrue);
    expect(items[3].columns.last, isNull);
  });

  test('a block of another config version is not editable', () {
    final item = LayoutItem({'id': 'x', 'key': 'library_row', 'version': 1});
    expect(item.typeIn(_catalog), isNull);
  });

  test(
    'a version newer than the app knows is read-only and goes back untouched',
    () {
      const newer = ProfileBlockType(key: 'library_row', version: 3);
      final raw = {
        'id': 'x',
        'key': 'library_row',
        'version': 3,
        'config': {'shape': 'unseen'},
      };
      expect(LayoutItem.supports(newer), isFalse);
      expect(LayoutItem.supports(_type('library_row')), isTrue);
      expect(LayoutItem(raw).typeIn([..._catalog, newer]), isNull);
      final draft = ProfileLayoutDraft([raw]);
      expect(draft.problems([..._catalog, newer]), isEmpty);
      expect(draft.toJson(), [raw]);
    },
  );

  test('a split newer than the app keeps its columns untouched', () {
    const newerSplit = ProfileBlockType(key: 'split', version: 2);
    final raw = {
      'id': 's',
      'key': 'split',
      'version': 2,
      'config': {
        'columns': [
          {
            'id': 'a',
            'key': 'text',
            'version': 1,
            'config': <String, dynamic>{},
          },
          null,
          {'id': 'b', 'keep': true},
        ],
        'gap': 'wide',
      },
    };
    final catalog = [..._catalog, newerSplit];
    expect(LayoutItem(raw).columnsEditableIn(catalog), isFalse);
    expect(
      ProfileLayoutDraft(_saved()).items[3].columnsEditableIn(catalog),
      isTrue,
    );
    final draft = ProfileLayoutDraft([raw]);
    expect(draft.problems(catalog), isEmpty);
    expect(draft.toJson(), [raw]);
  });

  test('a new block has a uuid, the catalog version and its required config', () {
    final draft = ProfileLayoutDraft(const []);
    draft.add(_type('stack'));
    final json = draft.toJson().single;
    expect(json.keys, ['id', 'key', 'version', 'config']);
    expect(
      json['id'],
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(json['version'], 1);
    expect(json['config'], {'stack_id': null, 'layout': 'row'});
    expect(draft.changed, isTrue);
  });

  test('a new split block starts with two empty columns', () {
    final draft = ProfileLayoutDraft(const [])..add(_type('split'));
    expect(draft.toJson().single['config'], {
      'columns': [null, null],
    });
  });

  test('no more than 20 blocks', () {
    final draft = ProfileLayoutDraft(const []);
    for (var i = 0; i < 20; i++) {
      expect(draft.add(_type('stats_overview')), isTrue);
    }
    expect(draft.full, isTrue);
    expect(draft.add(_type('text')), isFalse);
    expect(draft.toJson(), hasLength(20));
  });

  test('move, remove and config edits change the layout', () {
    final draft = ProfileLayoutDraft(_saved());
    draft.move(0, 2);
    expect(draft.items.map((i) => i.id.substring(0, 1)), ['2', '3', '1', '4']);
    draft.move(2, 0);
    expect(draft.changed, isFalse);
    draft.setConfig(0, {
      'sort_by': 'default',
      'future_field': {'a': 1},
    });
    expect(draft.toJson().first['config']['sort_by'], 'default');
    draft.removeAt(1);
    expect(draft.toJson(), hasLength(3));
  });

  test('split columns take a new block, a config edit and a removal', () {
    final draft = ProfileLayoutDraft(_saved());
    draft.setColumn(3, 1, _type('text'));
    var cols = draft.toJson()[3]['config']['columns'] as List;
    expect(cols.first, {
      'id': '55555555-5555-4555-8555-555555555555',
      'keep': true,
    });
    expect((cols.last as Map)['key'], 'text');
    draft.setConfig(3, {'title': 'T', 'body': 'B'}, column: 1);
    cols = draft.toJson()[3]['config']['columns'] as List;
    expect((cols.last as Map)['config'], {'title': 'T', 'body': 'B'});
    draft.setColumn(3, 0, null);
    cols = draft.toJson()[3]['config']['columns'] as List;
    expect(cols.first, isNull);
  });

  test('problems name the block, column and field', () {
    final draft = ProfileLayoutDraft(_saved());
    draft.setColumn(3, 1, _type('text'));
    final problems = draft.problems(_catalog);
    expect(problems.single.index, 3);
    expect(problems.single.column, 1);
    expect(problems.single.field, 'body');
  });

  test('a stored block is only checked once it is edited', () {
    final stored = {
      'id': '77777777-7777-4777-8777-777777777777',
      'key': 'text',
      'version': 1,
      'config': {'body': ''},
    };
    final draft = ProfileLayoutDraft([stored]);
    expect(draft.problems(_catalog), isEmpty);
    draft.setConfig(0, {'body': '', 'title': 'Now edited'});
    expect(draft.problems(_catalog).single.field, 'body');
  });
}
