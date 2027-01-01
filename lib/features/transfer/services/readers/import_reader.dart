import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' show max;
import 'dart:typed_data';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_file.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';
import 'package:mangabaka_app/features/transfer/services/readers/mihon_backup.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_columns.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_reader.dart';
import 'package:mangabaka_app/features/transfer/services/readers/tracker_files.dart';

/// Turns whatever the user picked or pasted into entries, recognising the format by its content.
abstract final class ImportReader {
  /// Also caps gzip expansion: a small .gz can inflate a thousand-fold and exhaust memory.
  static const int maxBytes = 50 * 1024 * 1024;

  static const int maxEntries = 50000;

  static ImportFile bytes(Uint8List bytes, {String name = ''}) {
    if (bytes.length > maxBytes) {
      throw const TransferException('import_file_failed');
    }
    final data = _unzipped(bytes);
    final content = _text(data);
    // A small unzipped backup is valid text too, full of control characters.
    if (content != null && !_control.hasMatch(content)) {
      return text(content, name: name);
    }
    final backup = MihonBackup.tryParse(data);
    if (backup == null) {
      if (content != null) return text(content, name: name);
      throw const TransferException('import_file_failed');
    }
    return ImportFile(
      format: ImportFormat.mihon,
      entries: _clean(backup.entries),
      name: name,
      mihon: backup,
    );
  }

  /// [as] overrules what the text looks like.
  static ImportFile text(String text, {String name = '', ImportFormat? as}) {
    final format = as ?? detect(text);
    if (format == ImportFormat.table) {
      return table(
        _looksJson(text) ? TableReader.json(text) : TableReader.csv(text),
        name: name,
      );
    }
    final entries = switch (format) {
      ImportFormat.myAnimeList => TrackerFiles.myAnimeList(text),
      ImportFormat.mangaUpdates => TrackerFiles.mangaUpdates(
        text,
        fileName: name,
      ),
      ImportFormat.mangaBaka => TrackerFiles.mangaBaka(text),
      ImportFormat.comick => TrackerFiles.comick(text),
      _ => _plain(text),
    };
    return ImportFile(format: format, entries: _clean(entries), name: name);
  }

  static ImportFile table(ImportTable table, {String name = ''}) => ImportFile(
    format: ImportFormat.table,
    entries: _clean(TableReader.entries(table)),
    name: name,
    table: table,
  );

  static ImportFormat detect(String text) {
    final trimmed = text.trimLeft();
    if (trimmed.startsWith('<') && trimmed.contains('<myanimelist>')) {
      return ImportFormat.myAnimeList;
    }
    if (_looksJson(text)) return _detectJson(jsonDecode(text));

    // A title header is needed: a plain list whose titles hold commas must stay plain.
    final firstLine = trimmed.split(RegExp(r'\r?\n')).first;
    for (final delimiter in CsvText.delimiters) {
      final List<List<String>> rows;
      try {
        rows = CsvText.parse(firstLine, delimiter: delimiter);
      } on TransferException {
        continue;
      }
      final header = rows.firstOrNull ?? const [];
      final names = [for (final h in header) h.trim().toLowerCase()];
      if (TrackerFiles.isComick(names)) return ImportFormat.comick;
      if (header.length > 1 && header.any(TableColumns.namesTitle)) {
        return ImportFormat.table;
      }
    }
    return ImportFormat.plain;
  }

  static ImportFormat _detectJson(Object? decoded) {
    if (decoded is Map && decoded['entries'] is List) {
      return ImportFormat.mangaBaka;
    }
    final first = decoded is List ? decoded.firstOrNull : null;
    if (first is Map) {
      if (first.containsKey('titles') || first['entry'] is Map) {
        return ImportFormat.mangaBaka;
      }
      const theirs = {'id', 'title', 'volume', 'chapter', 'rating'};
      if (first['id'] is int &&
          first.containsKey('title') &&
          theirs.containsAll(first.keys)) {
        return ImportFormat.mangaUpdates;
      }
    }
    return ImportFormat.table;
  }

  /// Only when it parses: "[Oshi no Ko]" is a title, not a JSON list.
  static bool _looksJson(String text) {
    final trimmed = text.trimLeft();
    if (!trimmed.startsWith('[') && !trimmed.startsWith('{')) return false;
    try {
      jsonDecode(trimmed);
      return true;
    } on FormatException {
      return false;
    }
  }

  static final _marker = RegExp(r'^\s*(?:[-*•]+|\d+[.)])\s+');

  /// The files of one export that comes in parts, one per list.
  static ImportFile join(List<ImportFile> files) => files.length == 1
      ? files.single
      : ImportFile(
          format: files.first.format,
          entries: _clean([for (final f in files) ...f.entries]),
          name: [for (final f in files) f.name].join(', '),
        );

  static List<ImportEntry> _plain(String text) => [
    for (final line in text.split(RegExp(r'\r?\n')))
      ImportEntry(line.replaceFirst(_marker, '').trim()),
  ];

  /// A manga and its novel share a title, so only entries without an id repeat by title.
  static String keyOf(ImportEntry entry) => entry.isIdentified
      ? '${entry.seriesId} ${entry.ids}'
      : entry.title.toLowerCase();

  static List<ImportEntry> _clean(List<ImportEntry> entries) {
    final byKey = <String, List<ImportEntry>>{};
    for (final entry in entries) {
      if (entry.title.isEmpty && !entry.isIdentified) continue;
      byKey.putIfAbsent(keyOf(entry), () => []).add(entry);
    }
    if (byKey.length > maxEntries) {
      throw const TransferException('import_too_many');
    }
    return [
      for (final rows in byKey.values)
        rows.length == 1 ? rows.single : _merged(rows),
    ];
  }

  /// One series its source lists more than once: as far as any of [rows] is, on all their lists,
  /// and otherwise what the furthest says, with its gaps filled from the others.
  static ImportEntry _merged(List<ImportEntry> rows) {
    num chapter(ImportEntry row) => row.values.chapter ?? 0;
    num volume(ImportEntry row) => row.values.volume ?? 0;
    final furthest = rows.reduce((a, b) {
      final level = chapter(a) == chapter(b) && volume(a) == volume(b);
      final side = level ? null : Side.furthest(a.values, b.values);
      return side == Side.imported ? b : a;
    });
    final ranked = [furthest, ...rows];
    return ImportEntry(
      rows.first.title,
      seriesId: rows.first.seriesId,
      ids: rows.first.ids,
      values: EntryValues({
        for (final field in EntryField.values)
          field: ranked.map((row) => row.values[field]).nonNulls.firstOrNull,
        EntryField.chapter: rows.map(chapter).reduce(max),
        EntryField.volume: rows.map(volume).reduce(max),
      }),
      lists: {for (final row in rows) ...row.lists}.toList(),
      ratingStep: ranked
          .firstWhere((r) => r.values.rating != null, orElse: () => furthest)
          .ratingStep,
    );
  }

  static final _control = RegExp('[\x01-\x08\x0e-\x1f]');

  static String? _text(Uint8List data) {
    try {
      final text = utf8.decode(data);
      return text.contains('\u0000') ? null : text;
    } on FormatException {
      return null;
    }
  }

  static Uint8List _unzipped(Uint8List data) {
    if (data.length < 3 || data[0] != 0x1f || data[1] != 0x8b) return data;
    try {
      final out = BytesBuilder(copy: false);
      final conversion = gzip.decoder.startChunkedConversion(_LimitedSink(out));
      conversion.add(data);
      conversion.close();
      return out.takeBytes();
    } catch (e, st) {
      LoggingService.logger.warning('Failed to unzip an import file', e, st);
      throw const TransferException('import_file_failed');
    }
  }
}

class _LimitedSink implements Sink<List<int>> {
  _LimitedSink(this._out);

  final BytesBuilder _out;

  @override
  void add(List<int> chunk) {
    _out.add(chunk);
    if (_out.length > ImportReader.maxBytes) {
      throw const FormatException('decompressed file is too large');
    }
  }

  @override
  void close() {}
}
