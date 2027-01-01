import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/models/review_outcome.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/filled_dates.dart';

/// The only place a review writes to the account. An old entry can never be put back, because the
/// server takes no entry for a merged or removed series. So it goes last: after a backup, and after
/// the account was read back with everything on the new entry.
class SeriesReviewWriter {
  SeriesReviewWriter({
    required Future<AccountSnapshot> Function() readAccount,
    required ReviewBackups backups,
    required AccountWriter writer,
    required Future<void> Function(String seriesId) deleteEntry,
  }) : _read = readAccount,
       _backups = backups,
       _writer = writer,
       _dates = FilledDates(readAccount, writer),
       _deleteEntry = deleteEntry;

  static final _logger = LoggingService.logger;

  final Future<AccountSnapshot> Function() _read;
  final ReviewBackups _backups;
  final AccountWriter _writer;
  final FilledDates _dates;
  final Future<void> Function(String seriesId) _deleteEntry;

  /// Throws before anything is written when the account can't be read or backed up.
  Future<ReviewOutcome> settle(List<ReviewItem> items) async {
    if (items.any((i) => !i.isResolved)) {
      throw ArgumentError.value(items, 'items', 'has an open choice');
    }
    final before = await _read();
    final taken = <int>{};
    final ready = [
      for (final item in items)
        if (item.isBasedOn(before) &&
            (item.targetId == null || taken.add(item.targetId!)))
          item,
    ];
    final movedOn = items.length - ready.length;
    if (ready.isEmpty) return ReviewOutcome(account: before, movedOn: movedOn);

    final writes = {for (final item in ready) item: ?_write(item)};
    await _backups.prepare(before, ready, writes.values);
    for (final item in writes.keys) {
      item.wasSent = true;
    }

    final sendError = await _send(writes);
    final AccountSnapshot after;
    final Object? dateError;
    try {
      (after, dateError) = await _dates.clear(
        writes.isEmpty ? before : await _read(),
        {for (final item in ready) ?item.targetId: item.values},
      );
    } catch (e, st) {
      _logger.severe('A review could not be read back', e, st);
      await _backups.finish(null, ready, writes.values);
      return ReviewOutcome(
        failed: ready.length,
        movedOn: movedOn,
        error: sendError ?? e,
      );
    }

    for (final item in writes.keys) {
      item.wasSent = item.isIn(after[item.targetId]);
    }
    final landed = [
      for (final item in ready)
        if (item.target == null || _isClean(item, after[item.targetId])) item,
    ];
    final (left, done, deleteError) = await _remove(landed, after);
    await _backups.finish(left, ready, writes.values);
    final failed = ready.length - done;
    return ReviewOutcome(
      account: left,
      done: done,
      failed: failed,
      movedOn: movedOn,
      error: failed == 0 ? null : sendError ?? dateError ?? deleteError,
    );
  }

  static bool _isClean(ReviewItem item, AccountEntry? now) =>
      item.isIn(now) && FilledDates.on(now, item.values).isEmpty;

  /// Null when the new entry already holds everything.
  static PlannedWrite? _write(ReviewItem item) {
    final target = item.target;
    if (target == null) return null;
    final now = item.current;
    final values = item.values;
    final lists = item.listIds;
    final changed = now == null
        ? values
        : EntryValues({
            for (final field in values.fields)
              if (values[field] != now.values[field]) field: values[field],
          });
    final movesLists = now == null || !now.listIds.containsAll(lists);
    if (now != null && changed.isEmpty && !movesLists) return null;
    return PlannedWrite(
      seriesId: item.targetId!,
      title: target.title,
      isNew: now == null,
      values: changed,
      listIds: movesLists ? lists : null,
    );
  }

  Future<Object?> _send(Map<ReviewItem, PlannedWrite> writes) async {
    for (final isNew in [true, false]) {
      final requests = [
        for (final MapEntry(key: item, value: write) in writes.entries)
          if (write.isNew == isNew)
            {
              ...write.toRequest(),
              if (isNew) ...item.values.toApi(only: EntryField.values),
            },
      ];
      if (requests.isEmpty) continue;
      final (_, error) = await _writer.run(requests, insertOnly: isNew);
      if (error != null) return error;
    }
    return null;
  }

  /// Takes the old entries of [items] out. Returns the account without them, or null when nobody
  /// knows how it was left, and how many are gone.
  Future<(AccountSnapshot?, int, Object?)> _remove(
    List<ReviewItem> items,
    AccountSnapshot account,
  ) async {
    final removed = <int>{};
    Object? error;
    for (final item in items) {
      try {
        await _deleteEntry('${item.seriesId}');
        removed.add(item.seriesId);
      } catch (e, st) {
        _logger.warning('An old entry could not be removed', e, st);
        error = e;
        if (e is! ApiException) break;
      }
    }
    if (error == null) {
      final left = {...account.entries}
        ..removeWhere((id, _) => removed.contains(id));
      return (
        AccountSnapshot(entries: left, lists: account.lists),
        removed.length,
        null,
      );
    }
    try {
      // One without an answer may be gone all the same.
      final left = await _read();
      final gone = items.where((i) => left[i.seriesId] == null).length;
      return (left, gone, error);
    } catch (e, st) {
      _logger.warning('The library could not be read again', e, st);
      return (null, removed.length, error);
    }
  }
}
