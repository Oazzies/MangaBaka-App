import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_draft.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_preview.dart';

import '../../support/profile_block_fixtures.dart';

LayoutItem _item(Map<String, dynamic> block, {Map<String, dynamic>? config}) =>
    LayoutItem({
      'id': block['id'],
      'key': block['key'],
      'version': block['version'],
      'config': config ?? block['config'],
    });

void main() {
  final saved = ProfileBlock.listFrom([
    ProfileBlockFixtures.stats(),
    ProfileBlockFixtures.text(),
  ]);

  test('an unchanged block keeps the data the server rendered', () {
    final preview = layoutPreview(
      [_item(ProfileBlockFixtures.stats())],
      saved,
      pending: 'Shows once saved',
    );
    expect(preview.single, same(saved.first));
  });

  test('an edited text block renders from its config', () {
    final preview = layoutPreview(
      [
        _item(
          ProfileBlockFixtures.text(),
          config: {'title': 'New', 'body': 'Fresh'},
        ),
      ],
      saved,
      pending: 'Shows once saved',
    );
    final text = preview.single as TextBlock;
    expect(text.isReady, isTrue);
    expect(text.body, 'Fresh');
  });

  test('a new data block waits for the save, saying so', () {
    final preview = layoutPreview(
      [
        LayoutItem({
          'id': 'new',
          'key': 'library_row',
          'version': 2,
          'config': <String, dynamic>{},
        }),
        const LayoutItem({'id': 'gone', 'keep': true}),
      ],
      saved,
      pending: 'Shows once saved',
    );
    expect(preview.single.isReady, isFalse);
    expect(preview.single.stateDescription, 'Shows once saved');
  });
}
