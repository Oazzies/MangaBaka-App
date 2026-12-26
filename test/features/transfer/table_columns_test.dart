import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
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
      isNot(TableField.readLink),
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
