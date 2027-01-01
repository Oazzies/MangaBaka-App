import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';

class SeriesReview {
  const SeriesReview({this.items = const [], this.unresolved = 0});

  final List<ReviewItem> items;

  /// How many could not be looked up this time.
  final int unresolved;
}

/// Finds out what became of the library series that were merged or removed. Only reads the account.
class SeriesReviewLoader {
  SeriesReviewLoader({
    required Future<AccountSnapshot> Function() readAccount,
    required Future<Iterable<Series>> Function() flagged,
    required Future<SeriesLookup> Function(List<String> ids) lookUp,
    required Future<void> Function(List<Series> series) saveSeries,
  }) : _read = readAccount,
       _flagged = flagged,
       _lookUp = lookUp,
       _saveSeries = saveSeries;

  /// The series of [entries] that need the user, without the ones they chose to keep.
  static Iterable<Series> flaggedIn(Iterable<LibraryEntry> entries) {
    final kept = {...SettingsManager().keptRemovedSeries};
    return [
      for (final entry in entries)
        if (entry.series.isGone && !kept.contains(entry.series.id))
          entry.series,
    ];
  }

  static const int _maxHops = 5;
  static final _logger = LoggingService.logger;

  final Future<AccountSnapshot> Function() _read;

  /// Library series this device knows to be merged or removed.
  final Future<Iterable<Series>> Function() _flagged;
  final Future<SeriesLookup> Function(List<String> ids) _lookUp;
  final Future<void> Function(List<Series> series) _saveSeries;

  /// Per old series id the series itself and the one it became, if any.
  Map<String, (Series, Series?)> _resolved = const {};

  /// Everything that needs the user now. What is in [kept] and still fits keeps its choices.
  Future<SeriesReview> load([Iterable<ReviewItem> kept = const []]) async {
    final flagged = {for (final s in await _flagged()) s.id: s};
    if (flagged.isEmpty) return const SeriesReview();
    final account = await _read();
    // The library here can be behind.
    flagged.removeWhere((id, _) => account[int.tryParse(id)] == null);
    final unresolved = await _resolve(flagged);
    return SeriesReview(items: sort(account, kept), unresolved: unresolved);
  }

  /// The items as [account] is now. One of [kept] that still fits stays, with its choices.
  List<ReviewItem> sort(
    AccountSnapshot account, [
    Iterable<ReviewItem> kept = const [],
  ]) {
    final before = {for (final item in kept) item.series.id: item};
    final items = [
      for (final MapEntry(key: id, value: (series, target))
          in _resolved.entries)
        if (account[int.tryParse(id)] case final entry?)
          _keep(before[id], target, account) ??
              ReviewItem(
                series: series,
                entry: entry,
                target: target,
                current: account[int.tryParse(target?.id ?? '')],
              ),
    ];
    return items..sort((a, b) {
      final byKind = a.kind.index - b.kind.index;
      return byKind != 0 ? byKind : a.series.title.compareTo(b.series.title);
    });
  }

  static ReviewItem? _keep(
    ReviewItem? item,
    Series? target,
    AccountSnapshot account,
  ) {
    if (item == null || item.target?.id != target?.id) return null;
    if (item.isBasedOn(account)) return item;
    final now = account[item.targetId];
    return now != null &&
            item.wasSent &&
            item.isIn(now) &&
            item.entry.sameContent(account[item.seriesId])
        ? ReviewItem.written(item, now)
        : null;
  }

  void forget(ReviewItem item) => _resolved.remove(item.series.id);

  /// Follows every merge to where it ends. Returns how many that failed for. Of those, what was
  /// found out before still holds.
  Future<int> _resolve(Map<String, Series> flagged) async {
    final resolved = <String, (Series, Series?)>{};
    final old = {...flagged};
    final active = <Series>[];
    final failed = <String>{};
    var ask = {for (final id in flagged.keys) id: id};
    for (var hop = 0; hop < _maxHops && ask.isNotEmpty; hop++) {
      final answer = await _lookUp([
        ...{...ask.values},
      ]);
      final found = {for (final s in answer.series) s.id: s};
      final next = <String, String>{};
      for (final MapEntry(key: asked, value: id) in ask.entries) {
        if (answer.failed.contains(id)) {
          failed.add(asked);
          continue;
        }
        final isOld = asked == id;
        final series = found[id] ?? (isOld ? flagged[id] : null);
        // The catalog names it, so it's there. Without its data nobody knows that it's removed.
        if (series == null) {
          failed.add(asked);
          continue;
        }
        if (isOld) old[id] = series;
        if (!series.isGone) {
          isOld ? active.add(series) : resolved[asked] = (old[asked]!, series);
        } else if (series.mergedWith case final into?
            when into.isNotEmpty && series.state == 'merged') {
          next[asked] = into;
        } else if (series.state == 'merged' && !found.containsKey(id)) {
          failed.add(asked);
        } else {
          resolved[asked] = (old[asked]!, null);
        }
      }
      ask = next;
    }
    if (ask.isNotEmpty) {
      _logger.warning('${ask.length} merged series lead nowhere');
    }
    if (active.isNotEmpty) await _saveSeries(active);
    failed.addAll(ask.keys);
    for (final id in failed) {
      if (_resolved[id] case final known?) resolved[id] = known;
    }
    _resolved = resolved;
    return failed.where((id) => !resolved.containsKey(id)).length;
  }
}
