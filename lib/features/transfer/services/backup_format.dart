import 'dart:convert';

import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// Writes `V2_Library_Backup` of the API spec, so the website reads these files too. It refuses
/// keys the spec doesn't name.
abstract final class BackupFormat {
  static String write(
    AccountSnapshot account, {
    required DateTime at,
    Map<int, Series> series = const {},
    bool Function(AccountEntry entry)? where,
  }) {
    final entries = [
      for (final e in account.entries.values)
        if (where?.call(e) ?? true) e,
    ];
    return const JsonEncoder.withIndent('  ').convert({
      'schema_version': 2,
      'exported_at': at.toUtc().toIso8601String(),
      'lists': [
        for (final MapEntry(:key, :value) in account.lists.entries)
          {'id': key, 'name': value},
      ],
      'entries': [for (final e in entries) _entry(e, series[e.seriesId])],
    });
  }

  /// The inverse of [write]. Throws a [FormatException] or [TypeError] for anything else.
  static AccountSnapshot read(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    return AccountSnapshot(
      lists: {
        for (final l in json['lists'] as List)
          (l as Map)['id'] as int: l['name'] as String,
      },
      entries: {
        for (final e in json['entries'] as List)
          if (_read(e as Map) case final entry) entry.seriesId: entry,
      },
    );
  }

  static AccountEntry _read(Map<dynamic, dynamic> item) =>
      AccountEntry.fromJson({
        ...item['entry'] as Map,
        'series_id': (item['source'] as Map)['mangabaka'],
        'list_ids': item['lists'],
      });

  static Map<String, Object?> _entry(AccountEntry entry, Series? series) => {
    'entry': {
      ...entry.values.toApi(only: EntryField.values),
      'imported_at': null,
      'created_at': entry.createdAt,
      'updated_at': entry.updatedAt,
    },
    'source': {'mangabaka': entry.seriesId, ...sourceIds(series)},
    'titles': {
      'primary': _name(series?.title),
      'native': _name(series?.nativeTitle),
      'romanized': _name(series?.romanizedTitle),
    },
    'lists': entry.listIds.toList(),
  };

  static String? _name(String? title) =>
      title == null || title.trim().isEmpty ? null : title;

  static Map<String, String> sourceIds(Series? series) => {
    for (final site in TrackerSite.values)
      site.sourceKey: ?sourceId(series, site),
  };

  static String? sourceId(Series? series, TrackerSite site) {
    final source = series?.source?[site.sourceKey];
    final id = source is Map ? source['id'] : null;
    return id == null || '$id'.isEmpty ? null : '$id';
  }
}
