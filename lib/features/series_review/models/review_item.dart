import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';

extension GoneSeries on Series {
  /// Merged into another series or removed, so the server takes no new entry for it.
  bool get isGone => state == 'merged' || state == 'deleted';
}

/// In the order the review shows them.
enum ReviewKind {
  /// The series it was merged into is in the library too.
  combine,
  move,
  removed,
}

enum ReviewSide {
  old,
  current,

  /// Only for notes.
  both,
}

/// A library entry whose series was merged or removed, and what the user decided about it.
class ReviewItem {
  ReviewItem({
    required this.series,
    required this.entry,
    this.target,
    this.current,
  }) : _written = null {
    _chooseAhead();
  }

  /// [item] when a try put everything chosen on [current], so only the old entry has to go.
  ReviewItem.written(ReviewItem item, AccountEntry this.current)
    : series = item.series,
      entry = item.entry,
      target = item.target,
      wasSent = true,
      _written = item.values;

  /// The server takes no more.
  static const int maxLists = 30;

  final Series series;
  final AccountEntry entry;

  /// The series it was merged into; null when it was removed.
  final Series? target;

  /// The entry of [target], when the library has one.
  final AccountEntry? current;

  /// Whether a try put it on the new entry, or may have.
  bool wasSent = false;

  final EntryValues? _written;
  final Map<EntryField, ReviewSide> _choices = {};

  int get seriesId => entry.seriesId;
  int? get targetId => int.tryParse(target?.id ?? '');

  ReviewKind get kind => target == null
      ? ReviewKind.removed
      : current == null
      ? ReviewKind.move
      : ReviewKind.combine;

  /// Where the old entry says something the new one doesn't.
  late final List<FieldDifference> differences = [
    if (current?.values case final now? when _written == null)
      for (final field in EntryField.values)
        if (_told(entry.values, field) case final Object old)
          if (_told(now, field) case final value
              when !EntryComparison.same(field, value, old))
            FieldDifference(field, library: value, imported: old),
  ];

  /// Null for what an entry holds without anyone having set it.
  static Object? _told(EntryValues values, EntryField field) => switch (field) {
    EntryField.isPrivate => values.isPrivate,
    EntryField.priority when values.priority == EntryValues.defaultPriority =>
      null,
    _ => values[field],
  };

  ReviewSide? sideOf(FieldDifference difference) =>
      _choices[difference.field] ??
      (difference.isConflict ? null : ReviewSide.old);

  int get open => differences.where((d) => sideOf(d) == null).length;
  bool get isResolved => open == 0;

  /// The side all differing fields agree on, or null.
  ReviewSide? get side {
    final sides = {for (final d in differences) sideOf(d)};
    return sides.length == 1 ? sides.single : null;
  }

  void choose(EntryField field, ReviewSide side) => _choices[field] = side;

  void chooseAll(ReviewSide side) {
    for (final d in differences) {
      _choices[d.field] = side;
    }
  }

  /// What the new series' entry holds afterwards. A field that is still open stays as it is.
  EntryValues get values {
    if (_written case final values?) return values;
    final now = current?.values;
    if (now == null) return entry.values;
    return differences.fold(
      now,
      (values, d) => switch (sideOf(d)) {
        ReviewSide.old => values.withField(d.field, d.imported),
        ReviewSide.both => values.withField(
          d.field,
          '${d.library}\n\n${d.imported}',
        ),
        ReviewSide.current || null => values,
      },
    );
  }

  Set<int> get _allLists => {...?current?.listIds, ...entry.listIds};
  Set<int> get listIds => _allLists.take(maxLists).toSet();

  /// How many lists of the old entry no longer fit.
  int get listsLeftOut => _allLists.length - listIds.length;

  /// Whether [now] holds everything the new entry should.
  bool isIn(AccountEntry? now) =>
      now != null &&
      EntryComparison.holds(now.values, values) &&
      now.listIds.containsAll(listIds);

  bool isBasedOn(AccountSnapshot account) =>
      entry.sameContent(account[seriesId]) &&
      (current == null
          ? account[targetId] == null
          : current!.sameContent(account[targetId]));

  /// Where the answer is clear: the furthest progress with its status, and never less private.
  void _chooseAhead() {
    final now = current?.values;
    if (now == null) return;
    final ahead = _furthest(entry.values, now);
    for (final d in differences) {
      final side = switch (d.field) {
        EntryField.chapter ||
        EntryField.volume ||
        EntryField.rereads => _later(d.imported as num, d.library as num?),
        EntryField.state => ahead,
        EntryField.finishDate when entry.values.state != now.state => ahead,
        EntryField.startDate when d.isConflict =>
          (d.imported as String).compareTo(d.library! as String) < 0
              ? ReviewSide.old
              : ReviewSide.current,
        EntryField.finishDate when d.isConflict => ahead,
        EntryField.isPrivate =>
          d.imported == true ? ReviewSide.old : ReviewSide.current,
        _ => null,
      };
      if (side != null) _choices[d.field] = side;
    }
  }

  static ReviewSide _later(num old, num? now) =>
      old > (now ?? 0) ? ReviewSide.old : ReviewSide.current;

  /// The new series when they are level.
  static ReviewSide _furthest(EntryValues old, EntryValues now) {
    int stage(EntryValues v) => switch (v.state) {
      'plan_to_read' || 'considering' || null => 0,
      _ => 1,
    };
    final order = switch (Side.furthest(now, old)) {
      Side.imported => 1,
      Side.library => -1,
      null => stage(old) - stage(now),
    };
    return order > 0 ? ReviewSide.old : ReviewSide.current;
  }
}
