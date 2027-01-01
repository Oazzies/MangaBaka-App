import 'dart:math' show max;

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

/// A site whose ids MangaBaka knows, with its name in `/v1/source/…` and in a series' `source`.
enum TrackerSite {
  aniList('anilist', 'anilist'),
  myAnimeList('my-anime-list', 'my_anime_list'),
  mangaUpdates('manga-updates', 'manga_updates'),
  kitsu('kitsu', 'kitsu'),
  animePlanet('anime-planet', 'anime_planet');

  const TrackerSite(this.path, this.sourceKey);

  final String path;
  final String sourceKey;
}

enum ImportFormat {
  mangaBaka,
  myAnimeList,
  mangaUpdates,
  comick,
  mihon,
  table,
  plain,
}

/// One series as a file or another site describes it.
@immutable
class ImportEntry {
  const ImportEntry(
    this.title, {
    this.seriesId,
    this.ids = const {},
    this.values = EntryValues.empty,
    this.lists = const [],
    this.ratingStep = 1,
  });

  /// One series its source lists more than once: as far as any of [rows] is, on all their lists,
  /// and otherwise what the furthest says, with its gaps filled from the others.
  factory ImportEntry.merged(List<ImportEntry> rows) {
    num chapter(ImportEntry row) => row.values.chapter ?? 0;
    num volume(ImportEntry row) => row.values.volume ?? 0;
    final furthest = rows.reduce((a, b) {
      final ahead = chapter(b).compareTo(chapter(a));
      return ahead > 0 || (ahead == 0 && volume(b) > volume(a)) ? b : a;
    });
    final ranked = [furthest, ...rows];
    return ImportEntry(
      rows.first.title,
      seriesId: rows.first.seriesId,
      ids: rows.first.ids,
      values: EntryValues({
        for (final field in EntryField.values)
          field: ranked.map((row) => row.values[field]).nonNulls.firstOrNull,
        EntryField.chapter: rows.map(chapter).reduce(max),
        EntryField.volume: rows.map(volume).reduce(max),
      }),
      lists: {for (final row in rows) ...row.lists}.toList(),
      ratingStep: ranked
          .firstWhere((r) => r.values.rating != null, orElse: () => furthest)
          .ratingStep,
    );
  }

  final String title;

  /// The MangaBaka id, when the source carries one.
  final int? seriesId;
  final Map<TrackerSite, String> ids;
  final EntryValues values;
  final List<String> lists;

  /// How far apart two ratings of the source's scale are out of 100: 10 for a 1 to 10 score.
  final int ratingStep;

  String? get state => values.state;

  bool get isIdentified => seriesId != null || ids.isNotEmpty;

  ImportEntry copyWith({EntryValues? values, List<String>? lists}) =>
      ImportEntry(
        title,
        seriesId: seriesId,
        ids: ids,
        values: values ?? this.values,
        lists: lists ?? this.lists,
        ratingStep: ratingStep,
      );

  @override
  bool operator ==(Object other) =>
      other is ImportEntry &&
      other.title == title &&
      other.seriesId == seriesId &&
      other.ratingStep == ratingStep &&
      other.values == values &&
      mapEquals(other.ids, ids) &&
      listEquals(other.lists, lists);

  @override
  int get hashCode => Object.hash(title, seriesId, values, lists.length);

  @override
  String toString() =>
      'ImportEntry($title, $seriesId, $ids, $values, $lists, /$ratingStep)';
}

/// A failure the user can be told about: [key] is a localisation key.
class TransferException implements Exception {
  const TransferException(this.key);

  final String key;

  @override
  String toString() => 'TransferException($key)';
}
