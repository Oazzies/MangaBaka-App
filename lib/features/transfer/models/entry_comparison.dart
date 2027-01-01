import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// A field on which the import says something the library doesn't.
class FieldDifference {
  const FieldDifference(this.field, {this.library, required this.imported});

  final EntryField field;
  final Object? library;
  final Object imported;

  /// Filling a gap loses nothing; replacing a value does.
  bool get isConflict => library != null;
}

abstract final class EntryComparison {
  /// A field the import leaves open is never a difference: it has nothing to say about it.
  static List<FieldDifference> differences(
    EntryValues library,
    ImportEntry imported,
  ) => [
    for (final field in EntryField.values)
      if (imported.values[field] case final Object value)
        if (!same(
          field,
          library[field],
          value,
          ratingStep: imported.ratingStep,
        ))
          FieldDifference(field, library: library[field], imported: value),
  ];

  /// Whether [entry] says everything that [wanted] does.
  static bool holds(EntryValues entry, EntryValues wanted) =>
      wanted.fields.every((f) => same(f, entry[f], wanted[f]));

  /// Whether the server can have filled in [date] at [at]. Its day can be the one before or after
  /// the day here.
  static bool isFilledAt(String date, DateTime at) =>
      DateTime.parse(
        '${date}T00:00Z',
      ).difference(DateTime.utc(at.year, at.month, at.day)).inDays.abs() <=
      1;

  static bool same(
    EntryField field,
    Object? a,
    Object? b, {
    int ratingStep = 1,
  }) {
    if (a == b) return true;
    if (a == null || b == null) return false;
    return switch (field) {
      // An 8 out of 10 says nothing new about an 83 out of 100.
      EntryField.rating => ((a as int) - (b as int)).abs() < ratingStep,
      EntryField.note => _words(a as String) == _words(b as String),
      EntryField.readLink => _link(a as String) == _link(b as String),
      _ => false,
    };
  }

  static String _words(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String _link(String text) =>
      '${Uri.tryParse(text)?.normalizePath() ?? text}'.replaceFirst(
        RegExp(r'/$'),
        '',
      );
}
