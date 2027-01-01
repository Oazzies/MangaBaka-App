import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

/// One change an import sends: a series it adds, or the fields it changes on one already there.
class PlannedWrite {
  const PlannedWrite({
    required this.seriesId,
    required this.title,
    required this.isNew,
    required this.values,
    this.listIds,
    this.after,
  });

  factory PlannedWrite.fromJson(Map<String, dynamic> json) {
    final after = json['after'];
    return PlannedWrite(
      seriesId: json['series_id'] as int,
      title: json['title'] as String? ?? '',
      isNew: json['is_new'] as bool,
      values: EntryValues.fromApi(json['values'] as Map),
      listIds: (json['list_ids'] as List?)?.cast<int>().toSet(),
      after: after is Map ? AccountEntry.fromJson(after) : null,
    );
  }

  final int seriesId;
  final String title;
  final bool isNew;

  /// Only the fields this write touches.
  final EntryValues values;

  /// All lists the entry is on afterwards, or null when they stay as they are.
  final Set<int>? listIds;

  /// The entry as the account held it right after the import, with what the server filled in.
  final AccountEntry? after;

  /// Whether [entry] holds what this write asked for.
  bool isIn(AccountEntry? entry) =>
      entry != null &&
      EntryComparison.holds(entry.values, values) &&
      (listIds == null || setEquals(entry.listIds, listIds));

  /// Longer than an import takes, so an entry saved after it was saved by something else.
  static const _longest = Duration(hours: 1);

  /// Whether nobody touched [entry] since the import, which found it as [before] and began [at].
  bool isUntouched(AccountEntry entry, AccountEntry? before, DateTime at) {
    if (after != null) return entry.sameContent(after);
    // Nobody knows how the import left it, so what it can't have caused counts as touched.
    final saved = DateTime.tryParse(entry.updatedAt ?? '');
    if (saved != null && saved.isAfter(at.add(_longest))) return false;
    final old = before?.values ?? EntryValues.empty;
    final others = EntryField.values.where(
      (f) =>
          values[f] == null &&
          !(old[f] == null && _isDated(f, entry.values, at)),
    );
    return isIn(entry) &&
        (listIds != null ||
            setEquals(entry.listIds, before?.listIds ?? const {})) &&
        mapEquals(entry.values.toApi(only: others), old.toApi(only: others));
  }

  /// The server fills an empty start or finish date when the status changes.
  bool _isDated(EntryField field, EntryValues now, DateTime at) {
    if (values.state == null) return false;
    final date = switch (field) {
      EntryField.startDate => now.startDate,
      EntryField.finishDate => now.finishDate,
      _ => null,
    };
    return date != null && EntryComparison.isFilledAt(date, at);
  }

  PlannedWrite withAfter(AccountEntry? entry) => PlannedWrite(
    seriesId: seriesId,
    title: title,
    isNew: isNew,
    values: values,
    listIds: listIds,
    after: entry,
  );

  Map<String, Object?> toRequest() => {
    'series_id': seriesId,
    ...values.toApi(),
    if (listIds case final lists?) 'lists': lists.toList(),
  };

  Map<String, Object?> toJson() => {
    'series_id': seriesId,
    'title': title,
    'is_new': isNew,
    'values': values.toApi(),
    'list_ids': ?listIds?.toList(),
    if (after case final entry?)
      'after': {
        ...entry.values.toApi(),
        'series_id': entry.seriesId,
        'list_ids': entry.listIds.toList(),
      },
  };
}

/// What this device did to the account after a backup: the writes that were not undone, everything
/// in [ImportRecord.merged], and for which old series of those the new entry was put back.
typedef LaterChanges = ({
  List<PlannedWrite> written,
  Map<int, int> merged,
  Set<int> undone,
});

typedef UndoPlan = ({List<int> remove, List<AccountEntry> restore, int kept});

/// What an import did, kept next to its backup so that it can be undone.
class ImportRecord {
  const ImportRecord({
    required this.writes,
    this.createdLists = const [],
    this.merged = const {},
  });

  factory ImportRecord.fromJson(Map<String, dynamic> json) => ImportRecord(
    writes: [
      for (final w in json['writes'] as List)
        PlannedWrite.fromJson((w as Map).cast<String, dynamic>()),
    ],
    createdLists: (json['created_lists'] as List).cast<int>(),
    merged: {
      for (final MapEntry(:key, :value)
          in (json['merged'] as Map? ?? const {}).entries)
        int.parse(key as String): value as int,
    },
  );

  final List<PlannedWrite> writes;
  final List<int> createdLists;

  /// Per old series the one whose entry was to take over from it. An old entry that is gone since
  /// can't be put back.
  final Map<int, int> merged;

  /// What an undo does to the account as it is [now]. An entry touched since then is kept, and so
  /// is one that holds what a later import wrote. One that took over from an old entry that is gone
  /// is never removed, as it may hold the only data left of it.
  UndoPlan undo({
    required AccountSnapshot before,
    required AccountSnapshot now,
    required DateTime at,
    required LaterChanges since,
  }) {
    final tookOver = {
      for (final MapEntry(key: old, value: into) in since.merged.entries)
        if (now[old] == null && merged[old] != into) old: into,
    };
    final redone = {
      for (final MapEntry(key: old, value: into) in tookOver.entries)
        if (!since.undone.contains(old)) into,
      for (final later in since.written)
        if (later.isIn(now[later.seriesId])) later.seriesId,
    };
    final remove = <int>[];
    final restore = <AccountEntry>[];
    var kept = 0;
    for (final write in writes) {
      final entry = now[write.seriesId];
      final old = before[write.seriesId];
      if (entry == null) {
        if (!write.isNew) kept++;
      } else if (!write.isUntouched(entry, old, at)) {
        // An import cut short leaves the entries it never reached exactly as they were.
        if (write.isNew || !entry.sameContent(old)) kept++;
      } else if (redone.contains(write.seriesId) ||
          (write.isNew && tookOver.containsValue(write.seriesId))) {
        kept++;
      } else if (write.isNew) {
        remove.add(write.seriesId);
      } else if (old != null) {
        restore.add(old);
      }
    }
    return (remove: remove, restore: restore, kept: kept);
  }

  Map<String, Object?> toJson() => {
    'writes': [for (final w in writes) w.toJson()],
    'created_lists': createdLists,
    if (merged.isNotEmpty)
      'merged': {
        for (final MapEntry(:key, :value) in merged.entries) '$key': value,
      },
  };
}

enum BackupReason { beforeImport, beforeUndo, beforeReview }

/// A backup on this device, without its content.
class BackupInfo {
  const BackupInfo({
    required this.id,
    required this.at,
    required this.reason,
    required this.entries,
    this.canUndo = false,
  });

  final String id;
  final DateTime at;
  final BackupReason reason;
  final int entries;

  /// Whether an import followed this backup and has not been undone.
  final bool canUndo;
}
