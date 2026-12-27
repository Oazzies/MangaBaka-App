import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';

void main() {
  test('quoted cells hold delimiters, quotes and line breaks', () {
    expect(CsvText.parse('a,b\r\n"One, Piece","He said ""hi""\nthere"\r\n'), [
      ['a', 'b'],
      ['One, Piece', 'He said "hi"\nthere'],
    ]);
  });

  test('a quote inside a bare cell is just a character', () {
    expect(CsvText.parse('title,note\nA,5" tall\nB,x'), [
      ['title', 'note'],
      ['A', '5" tall'],
      ['B', 'x'],
    ]);
  });

  test('an unclosed quote is refused, as it would swallow the rest', () {
    expect(
      () => CsvText.parse('title\n"A\nB\nC'),
      throwsA(isA<TransferException>()),
    );
  });

  test('blank rows go, trailing empty cells stay', () {
    expect(CsvText.parse('\uFEFFa,b\n\n1,\n,\n2,3'), [
      ['a', 'b'],
      ['1', ''],
      ['2', '3'],
    ]);
  });

  test('finds the delimiter that splits the rows evenly', () {
    expect(CsvText.parseAny('title;note\nA;x, y\nB;z').last, ['B', 'z']);
    expect(CsvText.parseAny('title\tnote\nA\tx').last, ['A', 'x']);
  });

  test('a written cell reads back the same', () {
    for (final value in ['plain', 'a,b', 'say "x"', 'two\nlines', 'a;b', '']) {
      expect(CsvText.parse('${CsvText.cell(value)},end').single.first, value);
    }
  });
}
