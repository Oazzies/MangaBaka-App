import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

/// Backs the library up before a review writes to it, and keeps what the review did next to that.
class ReviewBackups {
  ReviewBackups(this._store, this._knownSeries);

  static final _logger = LoggingService.logger;

  final BackupStore _store;
  final Future<Map<int, Series>> Function() _knownSeries;

  _Visit? _visit;

  /// Makes sure that [account] can be found back, and that [items] are known to be settled by
  /// [writes] even when a crash cuts that short. Throws when either can't be saved.
  Future<void> prepare(
    AccountSnapshot account,
    List<ReviewItem> items,
    Iterable<PlannedWrite> writes,
  ) async {
    final visit = _visit = switch (_visit) {
      final visit? when visit.covers(account, items) => visit,
      _ => _Visit(await _save(account), account),
    };
    visit.merged.addAll({
      for (final item in items) item.seriesId: ?item.targetId,
    });
    await _record(visit, [...visit.writes.values, ...writes]);
  }

  /// [left] is the account after [items] were tried with [writes], or null when that is unknown.
  Future<void> finish(
    AccountSnapshot? left,
    List<ReviewItem> items,
    Iterable<PlannedWrite> writes,
  ) async {
    final visit = _visit!..left = left;
    // What is on disk since [prepare] already covers everything that can have happened.
    if (left == null) return;
    final tried = {for (final write in writes) write.seriesId: write};
    for (final item in items) {
      // A second try that had nothing left to write can still have taken out a date.
      final write = tried[item.targetId] ?? visit.writes[item.targetId];
      final now = left[item.targetId];
      if (write != null && write.isIn(now)) {
        visit.writes[write.seriesId] = write.withAfter(now);
      }
    }
    try {
      await _record(visit, visit.writes.values);
    } on TransferException catch (e, st) {
      _logger.warning('The record from before the review stays', e, st);
    }
  }

  Future<String> _save(AccountSnapshot account) async {
    var series = const <int, Series>{};
    try {
      series = await _knownSeries();
    } catch (e, st) {
      // Titles only make the file readable; the ids are what a restore uses.
      _logger.warning('A backup is saved without titles', e, st);
    }
    final info = await _store.save(
      account,
      reason: BackupReason.beforeReview,
      series: series,
    );
    return info.id;
  }

  /// Only what changed an entry that was there can be undone. Taking a move back would delete the
  /// new entry while the old one can't return.
  Future<void> _record(_Visit visit, Iterable<PlannedWrite> writes) async {
    if (visit.merged.isEmpty) return;
    await _store.saveRecord(
      visit.backupId,
      ImportRecord(
        writes: [
          for (final write in writes)
            if (!write.isNew) write,
        ],
        merged: visit.merged,
      ),
    );
  }
}

/// One backup covers a visit for as long as nobody else changes the library. Backups are limited,
/// so one per series would push out those of earlier imports.
class _Visit {
  _Visit(this.backupId, this.backup) : left = backup;

  final String backupId;
  final AccountSnapshot backup;

  /// What reached the account since the backup, per series.
  final Map<int, PlannedWrite> writes = {};

  /// Per old series the one it goes into.
  final Map<int, int> merged = {};

  /// The account as this visit left it, or null when that is unknown.
  AccountSnapshot? left;

  /// An undo goes back to the backup in one step. So the backup has to hold the new entry, which a
  /// move can have made after it, and nothing else can have gone into that since.
  bool covers(AccountSnapshot account, List<ReviewItem> items) =>
      _isStill(account) &&
      items.every(
        (i) =>
            (i.current == null || backup[i.targetId] != null) &&
            !merged.entries.any(
              (e) => e.value == i.targetId && e.key != i.seriesId,
            ),
      );

  bool _isStill(AccountSnapshot account) {
    final left = this.left;
    return left != null &&
        left.entries.length == account.entries.length &&
        left.entries.entries.every((e) => e.value.sameContent(account[e.key]));
  }
}
