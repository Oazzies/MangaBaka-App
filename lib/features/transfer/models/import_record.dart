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
      values.fields.every(
        (f) => EntryComparison.same(f, entry.values[f], values[f]),
      ) &&
      (listIds == null || setEquals(entry.listIds, listIds));

  /// Whether nobody touched [entry] since the import.
  bool isUntouched(AccountEntry entry) =>
      after == null ? isIn(entry) : entry.sameContent(after);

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

/// What an import did, kept next to its backup so that it can be undone.
class ImportRecord {
  const ImportRecord({required this.writes, this.createdLists = const []});

  factory ImportRecord.fromJson(Map<String, dynamic> json) => ImportRecord(
    writes: [
      for (final w in json['writes'] as List)
        PlannedWrite.fromJson((w as Map).cast<String, dynamic>()),
    ],
    createdLists: (json['created_lists'] as List).cast<int>(),
  );

  final List<PlannedWrite> writes;
  final List<int> createdLists;

  Map<String, Object?> toJson() => {
    'writes': [for (final w in writes) w.toJson()],
    'created_lists': createdLists,
  };
}

enum BackupReason { beforeImport, beforeUndo }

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
