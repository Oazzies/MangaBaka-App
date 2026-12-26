import 'dart:math';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';
import 'package:mangabaka_app/features/transfer/services/backup_format.dart';

typedef OnMatch = void Function(int index, SeriesMatch match);

/// Finds the series of each imported entry: by its MangaBaka id, then by the id of a tracker, and
/// by title when it has neither.
class SeriesMatcher {
  SeriesMatcher({
    required Future<SeriesLookup> Function(List<String> ids) byId,
    required Future<List<Series>> Function(TrackerSite site, String id)
    bySource,
    required Future<List<Series>> Function(String title) byTitle,
    Map<int, Series> known = const {},
  }) : _byId = byId,
       _bySource = bySource,
       _byTitle = byTitle,
       _known = known {
    for (final series in known.values) {
      for (final site in TrackerSite.values) {
        final id = BackupFormat.sourceId(series, site);
        if (id != null) _knownBySource[(site, id.toLowerCase())] = series;
      }
    }
  }

  // The rate limiter paces the requests; this only keeps slow answers from holding up the rest.
  static const int _concurrency = 4;
  static const int _givesUpAfter = 5;
  static const int _batch = 50;
  static final _logger = LoggingService.logger;

  final Future<SeriesLookup> Function(List<String> ids) _byId;
  final Future<List<Series>> Function(TrackerSite site, String id) _bySource;
  final Future<List<Series>> Function(String title) _byTitle;

  /// Library series, which need no request.
  final Map<int, Series> _known;
  final Map<(TrackerSite, String), Series> _knownBySource = {};

  /// [allowNovels] is false for a source that only holds comics.
  Future<void> run(
    List<ImportEntry> entries, {
    required OnMatch onMatch,
    bool allowNovels = true,
    Iterable<int>? only,
    bool Function()? isStale,
  }) async {
    bool stopped() => isStale?.call() ?? false;
    final open = <int>[];
    final byId = <int, List<int>>{};
    for (final i in only ?? Iterable<int>.generate(entries.length)) {
      final entry = entries[i];
      final id = entry.seriesId;
      final known = _known[id] ?? _knownFor(entry);
      if (known != null) {
        onMatch(i, SeriesMatch.found(known));
      } else if (id != null) {
        byId.putIfAbsent(id, () => []).add(i);
      } else {
        open.add(i);
      }
    }

    final ids = byId.keys.toList();
    for (var i = 0; i < ids.length && !stopped(); i += _batch) {
      final chunk = ids.sublist(i, min(i + _batch, ids.length));
      final (found, failed) = await _catalog(chunk);
      if (stopped()) return;
      for (final id in chunk) {
        for (final index in byId[id]!) {
          if (found[id] case final series?) {
            onMatch(index, SeriesMatch.found(series));
          } else if (failed.contains(id)) {
            onMatch(index, const SeriesMatch.failed());
          } else {
            open.add(index);
          }
        }
      }
    }
    if (!stopped()) {
      await _search(entries, open, onMatch, allowNovels, stopped);
    }
  }

  Series? _knownFor(ImportEntry entry) {
    for (final MapEntry(key: site, value: id) in entry.ids.entries) {
      if (_knownBySource[(site, id.toLowerCase())] case final series?) {
        return series;
      }
    }
    return null;
  }

  /// A merged series answers with the one it became.
  Future<(Map<int, Series>, Set<int>)> _catalog(List<int> ids) async {
    final found = <int, Series>{};
    final failed = <int>{};
    var ask = {for (final id in ids) id: id};
    for (var hop = 0; hop < 3 && ask.isNotEmpty; hop++) {
      final SeriesLookup answer;
      try {
        answer = await _byId([
          for (final id in {...ask.values}) '$id',
        ]);
      } on AppException catch (e, st) {
        _logger.warning('Could not look up imported series', e, st);
        return (found, {...failed, ...ask.keys});
      }
      final series = {for (final s in answer.series) int.tryParse(s.id): s};
      final next = <int, int>{};
      for (final MapEntry(key: asked, value: id) in ask.entries) {
        final hit = series[id];
        final merged = int.tryParse(hit?.mergedWith ?? '');
        if (merged != null) {
          next[asked] = merged;
        } else if (hit != null &&
            (hit.state.isEmpty || hit.state == 'active')) {
          found[asked] = hit;
        } else if (answer.failed.contains('$id')) {
          failed.add(asked);
        }
      }
      ask = next;
    }
    return (found, failed);
  }

  Future<void> _search(
    List<ImportEntry> entries,
    List<int> open,
    OnMatch onMatch,
    bool allowNovels,
    bool Function() stopped,
  ) async {
    final answers = <String, Future<SeriesMatch>>{};
    var next = 0;
    var failuresInARow = 0;

    Future<void> worker() async {
      while (next < open.length && !stopped()) {
        final index = open[next++];
        final entry = entries[index];
        // Without a connection the rest would only fail one by one, minutes long.
        if (failuresInARow >= _givesUpAfter) {
          onMatch(index, const SeriesMatch.failed());
          continue;
        }
        try {
          final match = await answers.putIfAbsent(
            _key(entry),
            () => _lookUp(entry, allowNovels),
          );
          failuresInARow = 0;
          if (!stopped()) onMatch(index, match);
        } on AppException catch (e, st) {
          failuresInARow++;
          _logger.warning('Could not look up an imported series', e, st);
          if (!stopped()) onMatch(index, const SeriesMatch.failed());
        }
      }
    }

    await Future.wait([for (var i = 0; i < _concurrency; i++) worker()]);
  }

  static String _key(ImportEntry entry) => [
    for (final MapEntry(:key, :value) in entry.ids.entries)
      '${key.name}:$value',
    entry.title,
  ].join('\n');

  Future<SeriesMatch> _lookUp(ImportEntry entry, bool allowNovels) async {
    for (final MapEntry(key: site, value: id) in entry.ids.entries) {
      final found = await _bySource(site, id);
      if (found.isNotEmpty) return SeriesMatch.found(found.first);
    }
    if (entry.title.trim().isEmpty) return const SeriesMatch.notFound();
    return pick(
      entry.title,
      await _byTitle(entry.title.trim()),
      allowNovels: allowNovels,
      // The source named one series and it isn't here, so a title that fits may be another.
      isCertain: !entry.isIdentified,
    );
  }

  static SeriesMatch pick(
    String title,
    List<Series> candidates, {
    bool allowNovels = true,
    bool isCertain = true,
  }) {
    final usable = [
      for (final s in candidates)
        if (allowNovels || s.type != 'novel') s,
    ];
    if (usable.isEmpty) return const SeriesMatch.notFound();

    final wanted = titleKey(title);
    bool named(Series s) => [
      s.title,
      s.romanizedTitle,
      s.nativeTitle,
    ].any((t) => titleKey(t) == wanted);
    bool alsoNamed(Series s) =>
        s.secondaryTitles.any((t) => titleKey(t) == wanted);

    final ranked = [
      ...usable.where((s) => named(s) && _isComic(s)),
      ...usable.where((s) => named(s) && !_isComic(s)),
      ...usable.where((s) => !named(s) && alsoNamed(s)),
      ...usable.where((s) => !named(s) && !alsoNamed(s)),
    ];
    final groups = [
      ranked.where((s) => named(s) && _isComic(s)),
      ranked.where(named),
      ranked.where(alsoNamed),
    ];
    for (final group in groups) {
      if (group.isEmpty) continue;
      return isCertain && group.length == 1
          ? SeriesMatch.found(group.single, candidates: ranked)
          : SeriesMatch.choose(ranked);
    }
    return SeriesMatch.choose(ranked);
  }

  static bool _isComic(Series s) => s.type != 'novel' && s.type != 'other';

  static final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static String titleKey(String title) {
    final lower = title.trim().toLowerCase();
    final key = lower.replaceAll(_separators, '');
    return key.isEmpty ? lower : key;
  }
}
