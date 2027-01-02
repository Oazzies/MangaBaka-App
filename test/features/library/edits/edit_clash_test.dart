import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_clash.dart';

void main() {
  Object? settle(
    EntryEdit field,
    Object? own,
    Object? website, {
    required bool isWebsiteNewer,
  }) => settleClash(
    field,
    own: own,
    website: website,
    isWebsiteNewer: isWebsiteNewer,
  );

  for (final (field, own, website) in const [
    (EntryEdit.state, 'paused', 'dropped'),
    (EntryEdit.rating, 80, 60),
    (EntryEdit.rating, null, 60),
    (EntryEdit.rating, 80, null),
    (EntryEdit.priority, 30, 10),
  ]) {
    test('the newest ${field.name} wins, $own or $website', () {
      expect(settle(field, own, website, isWebsiteNewer: false), own);
      expect(settle(field, own, website, isWebsiteNewer: true), website);
    });
  }

  for (final field in const [EntryEdit.chapter, EntryEdit.volume]) {
    test('a newer ${field.name} never lowers the website', () {
      expect(settle(field, 11, 15, isWebsiteNewer: false), 15);
      expect(settle(field, 16, 15, isWebsiteNewer: false), 16);
      expect(settle(field, null, 15, isWebsiteNewer: false), 15);
      expect(settle(field, 11, null, isWebsiteNewer: false), 11);
    });

    test(
      'a ${field.name} set later on the website stands, also a lower one',
      () {
        expect(settle(field, 51, null, isWebsiteNewer: true), isNull);
        expect(settle(field, 51, 3, isWebsiteNewer: true), 3);
      },
    );
  }

  for (final isWebsiteNewer in const [true, false]) {
    test('both notes stay, website newer: $isWebsiteNewer', () {
      Object? note(String own, String website) =>
          settle(EntryEdit.note, own, website, isWebsiteNewer: isWebsiteNewer);
      expect(note('on the train', 'at home'), 'at home\n\non the train');
      expect(
        note('Great arc', 'Great arc, and the next'),
        'Great arc, and the next',
      );
      expect(
        note('Great arc, and the next', 'Great arc'),
        'Great arc, and the next',
      );
    });
  }

  test('a cleared note follows the newest', () {
    expect(settle(EntryEdit.note, null, 'text', isWebsiteNewer: false), isNull);
    expect(settle(EntryEdit.note, null, 'text', isWebsiteNewer: true), 'text');
    expect(settle(EntryEdit.note, 'text', null, isWebsiteNewer: true), isNull);
  });
}
