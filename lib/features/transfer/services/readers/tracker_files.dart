import 'dart:convert';

import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';
import 'package:mangabaka_app/features/transfer/services/readers/status_words.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

/// The export files of the trackers whose format is known.
abstract final class TrackerFiles {
  static List<ImportEntry> myAnimeList(String text) {
    final block = RegExp(r'<manga>(.*?)</manga>', dotAll: true);
    return [
      for (final match in block.allMatches(text)) ?_malEntry(match.group(1)!),
    ];
  }

  static ImportEntry? _malEntry(String body) {
    String? field(String tag) => _xmlField(body, tag);
    final title = field('manga_title') ?? '';
    final id = TableValues.positiveInt(field('manga_mangadb_id'));
    if (title.isEmpty && id == null) return null;

    final state = StatusWords.stateOf(field('my_status'));
    final rereading =
        field('my_rereading')?.toUpperCase() == 'YES' &&
        (state == 'reading' || state == 'completed');
    final score = EntryValues.number(field('my_score'));
    final priority = TableValues.priority(field('my_priority'));
    return ImportEntry(
      title,
      ids: {if (id != null) TrackerSite.myAnimeList: '$id'},
      values: EntryValues({
        EntryField.state: rereading ? 'rereading' : state,
        EntryField.chapter: field('my_read_chapters'),
        EntryField.volume: field('my_read_volumes'),
        EntryField.rating: score == null ? null : score * 10,
        EntryField.rereads: field('my_times_read'),
        EntryField.startDate: _malDate(field('my_start_date')),
        EntryField.finishDate: _malDate(field('my_finish_date')),
        EntryField.note: field('my_comments'),
        // MyAnimeList writes Low for every series the user never gave a priority.
        EntryField.priority: priority == 10 ? null : priority,
      }),
      lists: _names(TableValues.split(field('my_tags'))),
      ratingStep: 10,
    );
  }

  /// MyAnimeList keeps dates without a day or month as 2020-00-00.
  static String? _malDate(String? raw) => raw == null || raw.startsWith('0000')
      ? null
      : raw
            .replaceFirstMapped(
              RegExp(r'^(\d{4})-00-'),
              (m) => '${m.group(1)}-01-',
            )
            .replaceFirst(RegExp(r'-00$'), '-01');

  static String? _xmlField(String body, String tag) {
    final match = RegExp(
      '<$tag>\\s*(?:<!\\[CDATA\\[(.*?)\\]\\]>|(.*?))\\s*</$tag>',
      dotAll: true,
    ).firstMatch(body);
    final cdata = match?.group(1);
    if (cdata != null) return cdata.trim();
    return match
        ?.group(2)
        ?.trim()
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#039;', "'")
        .replaceAll('&amp;', '&');
  }

  /// One file per list, and only the file name says which list it is.
  static List<ImportEntry> mangaUpdates(String text, {String? fileName}) {
    final name = fileName?.toLowerCase() ?? '';
    final fromName = const {
      '_id0_': 'reading',
      '_id1_': 'plan_to_read',
      '_id2_': 'completed',
      '_id3_': 'dropped',
      '_id4_': 'paused',
    }.entries.where((e) => name.contains(e.key)).firstOrNull?.value;

    final decoded = _json(text);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is Map) ?_mangaUpdatesEntry(item, fromName),
    ];
  }

  static ImportEntry? _mangaUpdatesEntry(
    Map<dynamic, dynamic> item,
    String? state,
  ) {
    final title = TableValues.text(item['title']);
    if (title.isEmpty) return null;
    final id = item['id'];
    final rating = EntryValues.number(item['rating']);
    return ImportEntry(
      title,
      ids: {
        if (id is int && id > 0) TrackerSite.mangaUpdates: id.toRadixString(36),
      },
      values: EntryValues({
        EntryField.state: state ?? StatusWords.stateOf(item['status']),
        EntryField.chapter: item['chapter'],
        EntryField.volume: item['volume'],
        EntryField.rating: rating == null ? null : rating * 10,
      }),
    );
  }

  /// The site's own backup: version 2 holds an object, version 1 was a plain list of entries.
  static List<ImportEntry> mangaBaka(String text) {
    final decoded = _json(text);
    final raw = decoded is Map ? decoded['entries'] : decoded;
    if (raw is! List) return const [];
    final lists = decoded is Map ? decoded['lists'] : null;
    final names = {
      if (lists is List)
        for (final l in lists)
          if (l case {'id': final num id, 'name': final String name})
            id.toInt(): name,
    };
    return [
      for (final item in raw)
        if (item is Map) ?_mangaBakaEntry(item, names),
    ];
  }

  static ImportEntry? _mangaBakaEntry(
    Map<dynamic, dynamic> item,
    Map<int, String> names,
  ) {
    final titles = item['titles'];
    final title = [
      if (titles is Map) ...[
        titles['primary'],
        titles['romanized'],
        titles['native'],
      ],
      item['title'],
      item['name'],
    ].map(TableValues.text).firstWhere((t) => t.isNotEmpty, orElse: () => '');
    final source = item['source'];
    final ids = source is Map ? source : const {};
    // Before version 0.5 this app wrote the id next to the titles.
    final seriesId = TableValues.positiveInt(ids['mangabaka'] ?? item['id']);
    if (title.isEmpty && seriesId == null) return null;

    final entry = item['entry'];
    final lists = item['lists'];
    final values = EntryValues.fromApi(entry is Map ? entry : item);
    return ImportEntry(
      title,
      seriesId: seriesId,
      ids: {
        for (final site in TrackerSite.values)
          site: ?TableValues.siteId(site, ids[site.sourceKey]),
      },
      values: values.state == null
          ? values.withField(
              EntryField.state,
              StatusWords.stateOf(
                entry is Map ? entry['state'] : item['state'],
              ),
            )
          : values,
      lists: _names([
        if (lists is List)
          for (final l in lists)
            if (l is num) ?names[l.toInt()] else TableValues.text(l),
      ]),
    );
  }

  static bool isComick(List<String> header) =>
      {'hid', 'title', 'type'}.every(header.toSet().contains);

  static List<ImportEntry> comick(String text) {
    final rows = CsvText.parse(text);
    if (rows.isEmpty) return const [];
    final header = [for (final h in rows.first) h.trim().toLowerCase()];
    final entries = <ImportEntry>[];
    for (final row in rows.skip(1)) {
      String cell(String name) {
        final i = header.indexOf(name);
        return i == -1 || i >= row.length ? '' : row[i].trim();
      }

      if (cell('title').isEmpty) continue;
      final rating = EntryValues.number(cell('rating'));
      entries.add(
        ImportEntry(
          cell('title'),
          ids: {
            for (final (site, name) in const [
              (TrackerSite.aniList, 'anilist'),
              (TrackerSite.myAnimeList, 'mal'),
              (TrackerSite.mangaUpdates, 'mangaupdates'),
            ])
              site: ?TableValues.idsIn(cell(name))[site],
          },
          values: EntryValues({
            EntryField.state: StatusWords.stateOf(cell('type')),
            EntryField.chapter: cell('read'),
            EntryField.rating: rating == null ? null : rating * 10,
          }),
        ),
      );
    }
    return entries;
  }

  static Object? _json(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      throw const TransferException('import_file_broken');
    }
  }

  static List<String> _names(Iterable<String> names) => [
    ...{
      for (final n in names)
        if (n.trim().isNotEmpty) n.trim().replaceAll(RegExp(r'\s+'), ' '),
    },
  ];
}
