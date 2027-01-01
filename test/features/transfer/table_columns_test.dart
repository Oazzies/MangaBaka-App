import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/services/library_exporter.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_columns.dart';

void main() {
  List<TableField> fields(List<String> header, List<List<Object?>> rows) => [
    for (final c in TableColumns.fromHeader(header, rows)!.columns) c.field,
  ];

  test('knows columns by the names people give them', () {
    expect(
      fields(
        ['Manga Title', 'Reading Status', 'Score', 'Last chapter', 'Other'],
        [
          ['A', 'Reading', '8', '12', 'x'],
        ],
      ),
      [
        TableField.title,
        TableField.state,
        TableField.rating,
        TableField.chapter,
        TableField.skip,
      ],
    );
  });

  test(
    'a list column is a status or a collection, depending on its values',
    () {
      expect(
        fields(
          ['title', 'list'],
          [
            ['A', 'Reading'],
            ['B', 'Dropped'],
          ],
        ).last,
        TableField.state,
      );
      expect(
        fields(
          ['title', 'list'],
          [
            ['A', 'Favourites'],
            ['B', 'With my sister'],
          ],
        ).last,
        TableField.lists,
      );
    },
  );

  test('a link column full of tracker pages is not a reading link', () {
    expect(
      fields(
        ['title', 'url'],
        [
          ['A', 'https://myanimelist.net/manga/2'],
        ],
      ).last,
      TableField.links,
    );
  });

  test('the ratings of its own export are out of 100, however low', () {
    final account = AccountSnapshot(
      entries: {
        for (final (id, rating) in const [(1, 5), (2, 3)])
          id: AccountEntry(
            seriesId: id,
            values: EntryValues({
              EntryField.state: 'reading',
              EntryField.rating: rating,
            }),
          ),
      },
      lists: const {},
    );
    final text = LibraryExporter.build(
      ExportFormat.csv,
      account,
      series: const {},
      at: DateTime(2027),
    ).text;
    expect(
      [for (final e in ImportReader.text(text).entries) e.values.rating],
      [5, 3],
    );
    const old =
        'title,state,progress_chapter,progress_volume,rating,note\n'
        'A,reading,1,,4,\n';
    expect(ImportReader.text(old).entries.single.values.rating, 4);
    expect(
      ImportReader.text('title,rating\nA,4\n').entries.single.values.rating,
      80,
    );
  });

  test('a header without a single known name is no header', () {
    expect(
      TableColumns.fromHeader(
        ['Frieren', 'x'],
        [
          ['Berserk', 'y'],
        ],
      ),
      isNull,
    );
  });

  test('correcting a column takes the field from the one that had it', () {
    final table = TableColumns.fromHeader(
      ['title', 'english'],
      [
        ['Sousou no Frieren', 'Frieren'],
      ],
    )!;
    final fixed = table.assign(1, TableField.title);
    expect(
      [for (final c in fixed.columns) c.field],
      [TableField.skip, TableField.title],
    );
    expect(fixed.assign(1, TableField.skip).isUsable, isFalse);
  });
}
