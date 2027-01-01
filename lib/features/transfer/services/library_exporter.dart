import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/services/backup_format.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

/// Writes the library in formats this app and other trackers read back.
abstract final class LibraryExporter {
  static LibraryExport build(
    ExportFormat format,
    AccountSnapshot account, {
    required Map<int, Series> series,
    required DateTime at,
    bool Function(AccountEntry entry)? where,
  }) {
    final entries = [
      for (final e in account.entries.values)
        if (where?.call(e) ?? true) e,
    ];
    return switch (format) {
      ExportFormat.mangaBaka => LibraryExport(
        text: BackupFormat.write(account, at: at, series: series, where: where),
        count: entries.length,
      ),
      ExportFormat.myAnimeList => _myAnimeList(entries, account, series),
      ExportFormat.csv => LibraryExport(
        text: _csv(entries, account, series),
        count: entries.length,
      ),
      ExportFormat.plain => _plain(entries, series),
    };
  }

  static String fileName(ExportFormat format, DateTime at) =>
      'mangabaka-library-${at.toIso8601String().split('T').first}'
      '.${format.extension}';

  static String _title(Series? series) => [
    series?.title ?? '',
    series?.romanizedTitle ?? '',
    series?.nativeTitle ?? '',
  ].firstWhere((t) => t.trim().isNotEmpty, orElse: () => '');

  static LibraryExport _plain(
    List<AccountEntry> entries,
    Map<int, Series> series,
  ) {
    final titles = [
      for (final e in entries)
        if (_title(series[e.seriesId]) case final t when t.isNotEmpty) t,
    ];
    return LibraryExport(text: titles.join('\n'), count: titles.length);
  }

  static const csvColumns = [
    'title',
    'mangabaka_id',
    'anilist_id',
    'mal_id',
    'mangaupdates_id',
    'state',
    'progress_chapter',
    'progress_volume',
    'rating',
    'number_of_rereads',
    'start_date',
    'finish_date',
    'note',
    'read_link',
    'is_private',
    'priority',
    'lists',
  ];

  static String _csv(
    List<AccountEntry> entries,
    AccountSnapshot account,
    Map<int, Series> series,
  ) {
    final out = StringBuffer('${csvColumns.join(',')}\n');
    for (final e in entries) {
      final s = series[e.seriesId];
      final v = e.values;
      final cells = [
        _title(s),
        e.seriesId,
        BackupFormat.sourceId(s, TrackerSite.aniList),
        BackupFormat.sourceId(s, TrackerSite.myAnimeList),
        BackupFormat.sourceId(s, TrackerSite.mangaUpdates),
        v.state,
        v.chapter,
        v.volume,
        v.rating,
        v.rereads,
        v.startDate,
        v.finishDate,
        v.note,
        v.readLink,
        v.isPrivate,
        v.priority,
        TableValues.join(_lists(e, account)),
      ];
      out.writeln(cells.map(CsvText.cell).join(','));
    }
    return out.toString();
  }

  static List<String> _lists(AccountEntry entry, AccountSnapshot account) => [
    for (final id in entry.listIds) ?account.lists[id],
  ];

  static LibraryExport _myAnimeList(
    List<AccountEntry> entries,
    AccountSnapshot account,
    Map<int, Series> series,
  ) {
    final leftOut = <String>[];
    final blocks = StringBuffer();
    var count = 0;
    for (final e in entries) {
      final s = series[e.seriesId];
      final id = BackupFormat.sourceId(s, TrackerSite.myAnimeList);
      if (id == null) {
        final title = _title(s);
        leftOut.add(title.isEmpty ? '#${e.seriesId}' : title);
        continue;
      }
      count++;
      _writeManga(blocks, e, id, _title(s), _lists(e, account));
    }
    return LibraryExport(
      text:
          '<?xml version="1.0" encoding="UTF-8" ?>\n'
          '<myanimelist>\n'
          '  <myinfo>\n'
          '    <user_export_type>2</user_export_type>\n'
          '    <user_total_manga>$count</user_total_manga>\n'
          '  </myinfo>\n'
          '$blocks'
          '</myanimelist>\n',
      count: count,
      leftOut: leftOut,
    );
  }

  static const _malStates = {
    'reading': 'Reading',
    'rereading': 'Reading',
    'completed': 'Completed',
    'paused': 'On-Hold',
    'dropped': 'Dropped',
    'plan_to_read': 'Plan to Read',
    'considering': 'Plan to Read',
  };

  static void _writeManga(
    StringBuffer out,
    AccountEntry entry,
    String id,
    String title,
    List<String> lists,
  ) {
    final v = entry.values;
    // MyAnimeList counts whole chapters and scores from 1 to 10.
    final score = v.rating == null ? 0 : (v.rating! / 10).round().clamp(1, 10);
    final fields = {
      'manga_mangadb_id': id,
      'manga_title': _cdata(title),
      'manga_volumes': 0,
      'manga_chapters': 0,
      'my_id': 0,
      'my_read_volumes': v.volume?.floor() ?? 0,
      'my_read_chapters': v.chapter?.floor() ?? 0,
      'my_start_date': v.startDate ?? '0000-00-00',
      'my_finish_date': v.finishDate ?? '0000-00-00',
      'my_scanalation_group': _cdata(''),
      'my_score': score,
      'my_storage': '',
      'my_retail_volumes': 0,
      'my_status': _malStates[v.state],
      'my_comments': _cdata(v.note ?? ''),
      'my_times_read': v.rereads ?? 0,
      'my_tags': _cdata(
        [for (final l in lists) l.replaceAll(',', ' ')].join(', '),
      ),
      'my_priority': switch (v.priority) {
        < 15 => 'Low',
        > 25 => 'High',
        _ => 'Medium',
      },
      'my_reread_value': '',
      'my_rereading': v.state == 'rereading' ? 'YES' : 'NO',
      'update_on_import': 1,
    };
    out.writeln('  <manga>');
    for (final MapEntry(:key, :value) in fields.entries) {
      out.writeln('    <$key>$value</$key>');
    }
    out.writeln('  </manga>');
  }

  static final _notInXml = RegExp(
    r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]',
  );

  static String _cdata(String text) =>
      '<![CDATA[${text.replaceAll(_notInXml, '').replaceAll(']]>', ']] >')}]]>';
}
