import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';

/// What an import would do with a row, in the order the review shows them.
enum RowKind {
  /// Says something else than the library about at least one field.
  conflict,
  choose,
  notFound,
  failed,
  added,

  /// Only adds to what the library holds.
  fills,
  same,

  /// An earlier row is the same series.
  repeated,
  skipped,
  pending,
}

enum Side {
  library,
  imported;

  static Side? furthest(EntryValues library, EntryValues imported) {
    Side? ahead(num a, num b) => a == b
        ? null
        : a > b
        ? Side.library
        : Side.imported;
    int done(EntryValues v) => v.state == 'completed' ? 1 : 0;
    final byChapter = library.chapter != null && imported.chapter != null
        ? ahead(library.chapter!, imported.chapter!)
        : null;
    final byVolume = library.volume != null && imported.volume != null
        ? ahead(library.volume!, imported.volume!)
        : null;
    return byChapter ??
        byVolume ??
        ahead(done(library), done(imported)) ??
        ahead(library.chapter ?? 0, imported.chapter ?? 0) ??
        ahead(library.volume ?? 0, imported.volume ?? 0);
  }
}

/// One entry of the source with the series it was matched to and what the user decided about it.
class ImportRow {
  ImportRow(this.index, this.source) : entry = source;

  final int index;
  final ImportEntry source;

  /// [source] without what the user wants left out.
  ImportEntry entry;

  SeriesMatch? match;

  /// Picked by the user, over whatever [match] says.
  Series? picked;
  bool isSkipped = false;

  AccountEntry? library;
  List<FieldDifference> differences = const [];

  /// Which side wins per differing field. A gap in the library is filled unless this says
  /// otherwise; a conflict without a choice stays open.
  final Map<EntryField, Side> choices = {};

  void takeState(bool value) {
    entry = value
        ? source
        : source.copyWith(
            values: source.values.withField(EntryField.state, null),
          );
    choices.remove(EntryField.state);
  }

  Series? get series => picked ?? match?.series;
  int? get seriesId => int.tryParse(series?.id ?? '');

  Side? sideOf(FieldDifference difference) =>
      choices[difference.field] ??
      (difference.isConflict ? null : Side.imported);

  Iterable<FieldDifference> get conflicts =>
      differences.where((d) => d.isConflict);

  bool get isResolved => conflicts.every((d) => sideOf(d) != null);

  /// The side all differing fields agree on, or null.
  Side? get side {
    final sides = {for (final d in differences) sideOf(d)};
    return sides.length == 1 ? sides.single : null;
  }

  EntryValues get changes => EntryValues({
    for (final d in differences)
      if (sideOf(d) == Side.imported) d.field: d.imported,
  });
}
