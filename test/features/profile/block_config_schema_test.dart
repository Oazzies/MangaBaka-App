import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';

import '../../support/profile_catalog_fixtures.dart';

BlockConfigSchema _schema(String key) => BlockConfigSchema.fromJson(
  (ProfileCatalogFixtures.type(key)['config_schema'] as Map)
      .cast<String, dynamic>(),
);

ConfigField _field(String key, String name) =>
    _schema(key).fields.firstWhere((f) => f.name == name);

void main() {
  test('a schema is parsed once and shared', () {
    final raw = <String, dynamic>{'type': 'object'};
    expect(
      identical(BlockConfigSchema.of(raw), BlockConfigSchema.of(raw)),
      isTrue,
    );
  });

  test('reads every field kind the spec uses', () {
    expect(_field('text', 'title').kind, ConfigFieldKind.text);
    expect(_field('text', 'body').kind, ConfigFieldKind.markdown);
    expect(_field('stack', 'layout').kind, ConfigFieldKind.choice);
    expect(_field('stack', 'layout').options, ['row', 'grid']);
    expect(_field('stack', 'numbered').kind, ConfigFieldKind.boolean);
    expect(_field('stack', 'stack_id').kind, ConfigFieldKind.integer);
    expect(_field('stack', 'stack_id').nullable, isTrue);
    expect(_field('stack', 'stack_id').min, 1);
    expect(_field('activity_feed', 'limit').max, 20);
    expect(_field('library_row', 'state').kind, ConfigFieldKind.multiChoice);
    expect(_field('library_row', 'type').kind, ConfigFieldKind.multiChoice);
    expect(_field('library_row', 'list').kind, ConfigFieldKind.freeList);
    expect(_field('library_row', 'tag').integerItems, isTrue);
    expect(_field('library_row', 'tag').maxItems, 100);
    expect(_field('split', 'columns').kind, ConfigFieldKind.unknown);
  });

  test('a new block holds its required fields', () {
    expect(_schema('stack').initialConfig(), {
      'stack_id': null,
      'layout': 'row',
    });
    expect(_schema('text').initialConfig(), {'title': '', 'body': ''});
    expect(_schema('activity_feed').initialConfig(), isEmpty);
  });

  group('problems', () {
    test('a text block needs a body with something in it', () {
      final s = _schema('text');
      expect(s.problems({'title': '', 'body': ' \n '}).keys, ['body']);
      expect(s.problems({'title': '', 'body': 'Hi'}), isEmpty);
    });

    test('lengths, ranges, choices and item rules', () {
      final row = _schema('library_row');
      final p = row.problems({
        'title': 'x' * 321,
        'limit': 14,
        'sort_by': 'nonsense',
        'list': ['0'],
        'tag': [for (var i = 1; i <= 101; i++) i],
        'state': ['reading', 'flying'],
      });
      expect(p['title']?.key, 'profile_edit_field_too_long');
      expect(p['title']?.args, {'{n}': '320'});
      expect(p['limit']?.key, 'profile_edit_field_range');
      expect(p['sort_by']?.key, 'profile_edit_field_invalid');
      expect(p['list']?.key, 'profile_edit_field_invalid');
      expect(p['tag']?.key, 'profile_edit_field_too_many');
      expect(p['state']?.key, 'profile_edit_field_invalid');
      expect(
        row.problems({
          'limit': 13,
          'list': ['12'],
        }),
        isEmpty,
      );
    });

    test('a nullable required field may be null but not missing', () {
      final s = _schema('stack');
      expect(s.problems({'stack_id': null, 'layout': 'grid'}), isEmpty);
      expect(s.problems({'layout': 'grid'}).keys, ['stack_id']);
    });
  });

  test('emptying an optional field leaves it out', () {
    final title = _field('activity_feed', 'title');
    expect(
      BlockConfigSchema.withValue({'title': 'Old', 'limit': 3}, title, ''),
      {'limit': 3},
    );
    final stack = _field('stack', 'stack_id');
    expect(BlockConfigSchema.withValue({'stack_id': 4}, stack, null), {
      'stack_id': null,
    });
  });
}
