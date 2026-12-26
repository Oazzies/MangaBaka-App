import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';
import 'package:mangabaka_app/features/transfer/services/readers/mihon_backup.dart';

/// The rows of one import against the library as it was read, and what the user decided. Nothing
/// here writes: [plan] is what the import would do.
class ImportReview extends ChangeNotifier {
  ImportReview({
    required List<ImportEntry> entries,
    required this.account,
    String addAs = 'plan_to_read',
    bool useFileLists = true,
  }) : rows = [for (final (i, e) in entries.indexed) ImportRow(i, e)],
       _addAs = addAs,
       _useFileLists = useFileLists;

  final List<ImportRow> rows;
  final AccountSnapshot account;

  /// In the order they were found.
  final List<Series> found = [];

  String _addAs;
  bool _useFileStates = true;
  bool _useFileLists;
  List<String> _lists = const [];
  bool _replaceLists = false;
  final Set<String> publicLists = {};

  Map<RowKind, List<ImportRow>>? _byKind;
  late final List<RowKind> _kindOfRow = List.filled(
    rows.length,
    RowKind.pending,
  );
  ImportPlan? _plan;

  /// The status of a new series whose source says none.
  String get addAs => _addAs;
  set addAs(String value) => _change(() => _addAs = value);

  late final bool hasFileStates = rows.any((r) => r.source.state != null);

  /// Off, the import says nothing about statuses: new series get [addAs], the others keep theirs.
  bool get useFileStates => _useFileStates;
  set useFileStates(bool value) => _change(() {
    _useFileStates = value;
    for (final row in rows) {
      row.takeState(value);
      _compare(row);
    }
  });

  bool get useFileLists => _useFileLists;
  set useFileLists(bool value) => _change(() => _useFileLists = value);

  /// Lists every imported series goes on.
  List<String> get lists => _lists;
  set lists(List<String> value) => _change(() => _lists = value);

  bool get replaceLists => _replaceLists;
  set replaceLists(bool value) => _change(() => _replaceLists = value);

  late final bool hasFileLists = rows.any((r) => r.entry.lists.isNotEmpty);

  /// How many new series would get [addAs].
  int get withoutState =>
      of(RowKind.added).where((r) => r.entry.state == null).length;

  RowKind kindOf(ImportRow row) {
    _kinds;
    return _kindOfRow[row.index];
  }

  List<ImportRow> of(RowKind kind) => _kinds[kind] ?? const [];
  int count(RowKind kind) => of(kind).length;

  int get matched => rows.length - count(RowKind.pending);
  int get unresolved => of(RowKind.conflict).where((r) => !r.isResolved).length;

  /// What still needs the user first, and the order holds while they work through it.
  List<ImportRow> get inReviewOrder => [
    for (final kind in RowKind.values) ...of(kind),
  ];

  void setMatch(int index, SeriesMatch match) => _change(() {
    rows[index].match = match;
    if (match.series case final series?) found.add(series);
    _compare(rows[index]);
  });

  void pick(ImportRow row, Series series) => _change(() {
    row
      ..picked = series
      ..isSkipped = false
      ..choices.clear();
    _compare(row);
  });

  void setSkipped(ImportRow row, bool value) =>
      _change(() => row.isSkipped = value);

  void retrying(Iterable<ImportRow> rows) => _change(() {
    for (final row in rows) {
      row.match = null;
    }
  });

  void choose(ImportRow row, EntryField field, Side side) =>
      _change(() => row.choices[field] = side);

  void chooseSide(ImportRow row, Side side) => _change(() => _all(row, side));

  void chooseSideForAll(Side side) => _change(() {
    for (final row in of(RowKind.conflict)) {
      _all(row, side);
    }
  });

  static const _progress = {
    EntryField.state,
    EntryField.chapter,
    EntryField.volume,
    EntryField.startDate,
    EntryField.finishDate,
  };

  /// Takes the progress of whichever side read further. What says nothing about that, such as a
  /// rating, stays open.
  void chooseFurthestRead() => _change(() {
    for (final row in of(RowKind.conflict)) {
      final side = furthest(row.library!.values, row.entry.values);
      if (side == null) continue;
      for (final d in row.differences) {
        if (_progress.contains(d.field)) row.choices[d.field] = side;
      }
    }
  });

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

  static void _all(ImportRow row, Side side) {
    for (final d in row.differences) {
      row.choices[d.field] = side;
    }
  }

  void _compare(ImportRow row) {
    final library = account[row.seriesId];
    row
      ..library = library
      ..differences = library == null
          ? const []
          : EntryComparison.differences(library.values, row.entry);
  }

  void _change(VoidCallback change) {
    change();
    _byKind = null;
    _plan = null;
    notifyListeners();
  }

  Map<RowKind, List<ImportRow>> get _kinds => _byKind ??= _sort();

  Map<RowKind, List<ImportRow>> _sort() {
    final taken = <int>{};
    final sorted = <RowKind, List<ImportRow>>{};
    for (final row in rows) {
      final kind = _kindOfRow[row.index] = _sortOut(row, taken);
      (sorted[kind] ??= []).add(row);
    }
    return sorted;
  }

  RowKind _sortOut(ImportRow row, Set<int> taken) {
    if (row.isSkipped) return RowKind.skipped;
    final id = row.seriesId;
    if (id == null) {
      return switch (row.match?.status) {
        null => RowKind.pending,
        MatchStatus.choose => RowKind.choose,
        MatchStatus.failed => RowKind.failed,
        MatchStatus.found || MatchStatus.notFound => RowKind.notFound,
      };
    }
    if (!taken.add(id)) return RowKind.repeated;
    if (row.library == null) return RowKind.added;
    if (row.conflicts.isNotEmpty) return RowKind.conflict;
    return row.changes.isEmpty && !_movesLists(row)
        ? RowKind.same
        : RowKind.fills;
  }

  /// The lists [row] goes on, each named once.
  List<String> listsOf(ImportRow row) {
    final names = <String, String>{};
    for (final name in [..._lists, if (_useFileLists) ...row.entry.lists]) {
      names.putIfAbsent(AccountSnapshot.listKey(name), () => name.trim());
    }
    names.remove('');
    return names.values.toList();
  }

  /// Whether the import puts anything on a list.
  bool get setsLists => _lists.isNotEmpty || (_useFileLists && hasFileLists);

  /// Replacing needs a list to go to, or it would only take series off their lists.
  bool _replacesLists(ImportRow row) =>
      _replaceLists && listsOf(row).isNotEmpty;

  bool _movesLists(ImportRow row) {
    if (!setsLists) return false;
    final wanted = {for (final n in listsOf(row)) account.listNamed(n)};
    final current = row.library!.listIds;
    return wanted.any((id) => id == null || !current.contains(id)) ||
        (_replacesLists(row) && !wanted.containsAll(current));
  }

  /// A series with an open conflict is left out completely: half a change is worse than none.
  ImportPlan get plan => _plan ??= ImportPlan(
    [
      for (final row in of(RowKind.added)) _planned(row, _asNew(row)),
      for (final row in of(RowKind.fills)) _planned(row, row.changes),
      for (final row in of(RowKind.conflict))
        if (row.isResolved && (!row.changes.isEmpty || _movesLists(row)))
          _planned(row, row.changes),
    ],
    replaceLists: _replaceLists,
    publicLists: publicLists,
  );

  EntryValues _asNew(ImportRow row) => row.entry.state == null
      ? row.entry.values.withField(EntryField.state, _addAs)
      : row.entry.values;

  /// What the library holds for [row] once the plan is carried out.
  EntryValues resultOf(ImportRow row) {
    final library = row.library?.values;
    if (library == null) return _asNew(row);
    if (!row.isResolved) return library;
    final changes = row.changes;
    return changes.fields.fold(
      library,
      (values, field) => values.withField(field, changes[field]),
    );
  }

  /// [backup] with every matched series tracked on MangaBaka.
  Uint8List track(MihonBackup backup) {
    final byKey = {
      for (final row in rows)
        if (row.series != null && !row.isSkipped)
          ImportReader.keyOf(row.entry): row,
    };
    return backup.withTracking((entry) {
      final row = byKey[ImportReader.keyOf(entry)];
      return row == null
          ? null
          : MihonLink(
              seriesId: row.seriesId!,
              title: row.series!.title,
              values: resultOf(row),
            );
    });
  }

  ImportChange _planned(ImportRow row, EntryValues values) => ImportChange(
    seriesId: row.seriesId!,
    title: row.series!.title,
    values: values,
    lists: listsOf(row),
    basis: row.library,
  );
}
