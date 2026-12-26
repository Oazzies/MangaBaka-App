import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

void main() {
  List<(EntryField, bool)> compare(
    Map<EntryField, Object?> library,
    Map<EntryField, Object?> imported, {
    int ratingStep = 1,
  }) => [
    for (final d in EntryComparison.differences(
      EntryValues(library),
      ImportEntry('', values: EntryValues(imported), ratingStep: ratingStep),
    ))
      (d.field, d.isConflict),
  ];

  test('says nothing about a field the import leaves open', () {
    expect(
      compare(
        {EntryField.state: 'reading', EntryField.chapter: 12},
        {EntryField.state: 'reading', EntryField.chapter: 0},
      ),
      isEmpty,
    );
  });

  test('tells a gap from a conflict', () {
    expect(
      compare(
        {EntryField.state: 'reading', EntryField.chapter: 12},
        {
          EntryField.state: 'completed',
          EntryField.chapter: 12,
          EntryField.rating: 80,
        },
      ),
      [(EntryField.state, true), (EntryField.rating, false)],
    );
  });

  test('a coarser rating that agrees is not a difference', () {
    const library = {EntryField.rating: 83};
    expect(compare(library, {EntryField.rating: 80}, ratingStep: 10), isEmpty);
    expect(compare(library, {EntryField.rating: 80}), hasLength(1));
    expect(
      compare(library, {EntryField.rating: 70}, ratingStep: 10),
      hasLength(1),
    );
  });

  test('spacing in notes and a trailing slash in links do not count', () {
    expect(
      compare(
        {
          EntryField.note: 'Good  start\n',
          EntryField.readLink: 'https://example.org/a',
        },
        {
          EntryField.note: 'Good start',
          EntryField.readLink: 'https://example.org/a/',
        },
      ),
      isEmpty,
    );
  });
}
