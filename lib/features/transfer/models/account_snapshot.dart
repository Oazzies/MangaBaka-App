import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

/// A library entry as the account holds it, with everything the local copy leaves out.
@immutable
class AccountEntry {
  const AccountEntry({
    required this.seriesId,
    required this.values,
    this.listIds = const {},
    this.createdAt,
    this.updatedAt,
  });

  factory AccountEntry.fromJson(Map<dynamic, dynamic> json) {
    final id = json['series_id'];
    final lists = json['list_ids'];
    if (id is! num) throw const FormatException('entry without a series id');
    if (lists is! List) throw const FormatException('entry without its lists');
    final values = EntryValues.fromApi(json);
    if (values.state == null) throw const FormatException('unknown state');
    return AccountEntry(
      seriesId: id.toInt(),
      values: values,
      listIds: {
        for (final l in lists)
          if (l is num) l.toInt(),
      },
      createdAt: json['created_at'] as String?,
      updatedAt: json['updated_at'] as String?,
    );
  }

  final int seriesId;
  final EntryValues values;
  final Set<int> listIds;
  final String? createdAt;
  final String? updatedAt;

  /// This entry on only those of its lists that are in [lists].
  AccountEntry withListsIn(Map<int, String> lists) => AccountEntry(
    seriesId: seriesId,
    values: values,
    listIds: listIds.where(lists.containsKey).toSet(),
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  bool sameContent(AccountEntry? other) =>
      other != null &&
      other.values == values &&
      setEquals(other.listIds, listIds);
}

/// The whole account library at one moment.
@immutable
class AccountSnapshot {
  const AccountSnapshot({required this.entries, required this.lists});

  static const empty = AccountSnapshot(entries: {}, lists: {});

  final Map<int, AccountEntry> entries;

  /// List id to its name.
  final Map<int, String> lists;

  AccountEntry? operator [](int? seriesId) => entries[seriesId];

  static String listKey(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  int? listNamed(String name) {
    final key = listKey(name);
    for (final MapEntry(key: id, value: own) in lists.entries) {
      if (listKey(own) == key) return id;
    }
    return null;
  }
}
