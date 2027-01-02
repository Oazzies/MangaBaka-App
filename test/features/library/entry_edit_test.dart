import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';

void main() {
  test('nothing recorded is the same whichever way it is written', () {
    for (final field in const [
      EntryEdit.chapter,
      EntryEdit.volume,
      EntryEdit.rating,
    ]) {
      expect(field.encode(0), field.encode(null));
      expect(field.encode('12'), field.encode(12.0));
    }
    expect(EntryEdit.note.encode('  '), EntryEdit.note.encode(null));
    expect(EntryEdit.note.encode(' a '), EntryEdit.note.encode('a'));
    expect(EntryEdit.priority.encode(null), EntryEdit.priority.encode(20));
  });

  test('a request carries the API names, and 0 for a cleared number', () {
    expect(
      const {
        EntryEdit.state: 'paused',
        EntryEdit.chapter: null,
        EntryEdit.priority: 30,
        EntryEdit.note: null,
      }.toRequest(),
      {'state': 'paused', 'progress_chapter': 0, 'priority': 30, 'note': null},
    );
  });

  test('only the changed fields are written to the entry', () {
    final companion = const {EntryEdit.chapter: 6}.toCompanion();
    expect(companion.progressChapter.value, 6);
    expect(companion.state.present, isFalse);
    expect(companion.note.present, isFalse);
  });
}
