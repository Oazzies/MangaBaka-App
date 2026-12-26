import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// Reads and writes comma, semicolon and tab separated text.
abstract final class CsvText {
  static const delimiters = [',', ';', '\t'];

  /// Blank rows are left out. A quoted cell may hold the delimiter and line breaks.
  static List<List<String>> parse(String text, {String delimiter = ','}) {
    final source = text.startsWith('\uFEFF') ? text.substring(1) : text;
    final rows = <List<String>>[];
    var row = <String>[];
    var i = 0;

    void endRow() {
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    while (i < source.length) {
      final cell = StringBuffer();
      if (source[i] == '"') {
        i = _quoted(source, i + 1, cell);
      }
      while (i < source.length &&
          source[i] != delimiter &&
          source[i] != '\n' &&
          source[i] != '\r') {
        cell.write(source[i++]);
      }
      row.add(cell.toString());
      if (i >= source.length) break;
      if (source[i] == delimiter) {
        i++;
        if (i == source.length) row.add('');
        continue;
      }
      if (source[i] == '\r' && i + 1 < source.length && source[i + 1] == '\n') {
        i++;
      }
      i++;
      endRow();
    }
    endRow();
    return rows;
  }

  static int _quoted(String source, int start, StringBuffer cell) {
    var i = start;
    while (i < source.length) {
      if (source[i] != '"') {
        cell.write(source[i++]);
      } else if (i + 1 < source.length && source[i + 1] == '"') {
        cell.write('"');
        i += 2;
      } else {
        return i + 1;
      }
    }
    // Reading on would fold every later series into this one cell.
    throw const TransferException('import_file_broken');
  }

  /// The rows under the delimiter that splits the most of them like the first one.
  static List<List<String>> parseAny(String text) {
    List<List<String>>? best;
    var bestScore = -1;
    for (final delimiter in delimiters) {
      final List<List<String>> rows;
      try {
        rows = parse(text, delimiter: delimiter);
      } on TransferException {
        continue;
      }
      if (rows.isEmpty) return rows;
      final width = rows.first.length;
      final score = width < 2 ? 0 : rows.where((r) => r.length == width).length;
      if (score > bestScore) {
        best = rows;
        bestScore = score;
      }
    }
    if (best == null) throw const TransferException('import_file_broken');
    return best;
  }

  static String cell(Object? value) {
    final text = value == null ? '' : '$value';
    if (!text.contains(RegExp(r'[,;"\t\r\n]'))) return text;
    return '"${text.replaceAll('"', '""')}"';
  }
}
