import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/library_exporter.dart';
import 'package:mangabaka_app/features/transfer/services/readers/status_words.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

/// Works out what each column of an unknown file holds, from its name and its values.
abstract final class TableColumns {
  static const _names = <TableField, Set<String>>{
    TableField.title: {
      'title',
      'name',
      'series',
      'series_name',
      'series_title',
      'manga',
      'manga_title',
      'manga_name',
    },
    TableField.mangaBakaId: {
      'mangabaka',
      'mangabaka_id',
      'mangabaka_url',
      'mb',
      'mb_id',
    },
    TableField.aniListId: {
      'anilist',
      'anilist_id',
      'anilist_url',
      'al',
      'al_id',
    },
    TableField.malId: {
      'myanimelist',
      'myanimelist_id',
      'myanimelist_url',
      'mal',
      'mal_id',
      'mal_url',
      'manga_mangadb_id',
    },
    TableField.mangaUpdatesId: {
      'mangaupdates',
      'mangaupdates_id',
      'mangaupdates_url',
      'mu',
      'mu_id',
    },
    TableField.links: {
      'links',
      'link_list',
      'tracked_links',
      'trackers',
      'tracker',
      'sites',
      'urls',
      'link',
      'url',
      'ref',
      'reference',
    },
    TableField.state: {
      'status',
      'state',
      'reading_status',
      'read_status',
      'list_status',
      'my_status',
      'list',
    },
    TableField.rating: {
      'rating',
      'score',
      'my_score',
      'my_rating',
      'user_rating',
      'rate',
      'stars',
    },
    TableField.chapter: {
      'chapter',
      'chapters',
      'chapters_read',
      'chapter_read',
      'last_chapter_read',
      'last_chapter',
      'current_chapter',
      'progress',
      'progress_chapter',
      'read',
      'my_read_chapters',
    },
    TableField.volume: {
      'volume',
      'volumes',
      'volumes_read',
      'volume_read',
      'last_volume_read',
      'last_volume',
      'current_volume',
      'progress_volume',
      'my_read_volumes',
    },
    TableField.startDate: {
      'start',
      'started',
      'start_date',
      'started_at',
      'started_on',
      'date_started',
      'my_start_date',
    },
    TableField.finishDate: {
      'finish',
      'finished',
      'finish_date',
      'finished_at',
      'finished_on',
      'date_finished',
      'completed_at',
      'completed_on',
      'date_completed',
      'end_date',
      'my_finish_date',
    },
    TableField.rereads: {
      'rereads',
      'reread',
      're_reads',
      'reread_count',
      'times_reread',
      'times_read',
      'number_of_rereads',
      'my_times_read',
    },
    TableField.note: {'note', 'notes', 'comment', 'comments', 'my_comments'},
    TableField.readLink: {
      'read_link',
      'link',
      'url',
      'reading_link',
      'read_url',
    },
    TableField.isPrivate: {'private', 'is_private', 'hidden'},
    TableField.priority: {'priority', 'prio', 'my_priority'},
    TableField.lists: {
      'lists',
      'list',
      'collections',
      'collection',
      'shelves',
      'custom_lists',
      'folders',
      'tags',
      'my_tags',
    },
  };

  static String _slug(String header) => header
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  static bool namesTitle(String header) =>
      _names[TableField.title]!.contains(_slug(header));

  /// Null when no name is known, so a list without a header row can be told apart.
  static ImportTable? fromHeader(
    List<String> header,
    List<List<Object?>> rows,
  ) {
    final slugs = header.map(_slug).toList();
    if (!slugs.any((s) => _names.values.any((names) => names.contains(s)))) {
      return null;
    }
    final fields = List.filled(header.length, TableField.skip);
    for (final MapEntry(key: field, value: names) in _names.entries) {
      for (var i = 0; i < slugs.length; i++) {
        if (fields[i] != TableField.skip || !names.contains(slugs[i])) continue;
        if (!_fits(field, _column(rows, i))) continue;
        fields[i] = field;
        break;
      }
    }
    return build(header, fields, rows);
  }

  /// The columns of this app's own exports, as they are now and as they were up to 0.4.4.
  static const _ownHeaders = [
    LibraryExporter.csvColumns,
    ['title', 'state', 'progress_chapter', 'progress_volume', 'rating', 'note'],
  ];

  static ImportTable build(
    List<String> header,
    List<TableField> fields,
    List<List<Object?>> rows,
  ) {
    final slugs = header.map(_slug).toList();
    final isOwn = _ownHeaders.any((own) => listEquals(own, slugs));
    var scale = 100;
    var monthFirst = false;
    for (final (i, field) in fields.indexed) {
      final values = _column(rows, i);
      if (field == TableField.rating && !isOwn) {
        scale = TableValues.guessScale(values);
      }
      if (field == TableField.startDate || field == TableField.finishDate) {
        monthFirst = monthFirst || TableValues.isMonthFirst(values);
      }
    }
    return ImportTable(
      columns: [
        for (final (i, field) in fields.indexed)
          TableColumn(
            header: i < header.length && header[i].trim().isNotEmpty
                ? header[i].trim()
                : '${i + 1}',
            field: field,
            sample: _column(rows, i).firstOrNull ?? '',
          ),
      ],
      rows: rows,
      ratingScale: scale,
      monthFirst: monthFirst,
    );
  }

  static Iterable<String> _column(List<List<Object?>> rows, int index) => rows
      .where((r) => index < r.length)
      .map((r) => TableValues.text(r[index]))
      .where((v) => v.isNotEmpty);

  /// 'list' can name a status or a collection, and 'link' a tracker page: the values decide.
  static bool _fits(TableField field, Iterable<String> values) {
    if (values.isEmpty) return true;
    bool most(bool Function(String) test, [double share = 0.5]) =>
        values.where(test).length >= values.length * share;
    return switch (field) {
      TableField.state => most((v) => StatusWords.stateOf(v) != null, 0.3),
      TableField.links => most((v) => TableValues.idsIn(v).isNotEmpty),
      TableField.readLink => !most((v) => TableValues.idsIn(v).isNotEmpty, 0.8),
      TableField.rating ||
      TableField.chapter ||
      TableField.volume ||
      TableField.rereads => most((v) => num.tryParse(v) != null),
      _ => true,
    };
  }
}
