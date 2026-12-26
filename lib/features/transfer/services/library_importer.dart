import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/account_reader.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

/// The lists and deletes an import needs besides writing entries.
class AccountActions {
  const AccountActions({
    required this.createList,
    required this.deleteList,
    required this.deleteEntries,
  });

  final Future<int> Function(String name, {required bool isPrivate}) createList;
  final Future<void> Function(int id) deleteList;

  /// Any number of series; the ones that could not be deleted show up when read back.
  final Future<void> Function(List<int> seriesIds) deleteEntries;
}

/// The only place an import writes to the account. Nothing is written before a complete backup is
/// on disk, nothing that changed since the review is touched, and the result is read back.
class LibraryImporter {
  LibraryImporter({
    required AccountReader reader,
    required BackupStore backups,
    required AccountWriter writer,
    required AccountActions actions,
    Future<Map<int, Series>> Function()? knownSeries,
  }) : _reader = reader,
       _backups = backups,
       _writer = writer,
       _actions = actions,
       _knownSeries = knownSeries;

  static final _logger = LoggingService.logger;

  final AccountReader _reader;
  final BackupStore _backups;
  final AccountWriter _writer;
  final AccountActions _actions;
  final Future<Map<int, Series>> Function()? _knownSeries;

  Future<ImportOutcome> run(
    ImportPlan plan, {
    void Function(ImportStep step, int done)? onStep,
  }) async {
    onStep?.call(ImportStep.backingUp, 0);
    final account = await _reader.read();
    final backup = await _save(account, BackupReason.beforeImport);

    final movedOn = <ImportChange>[];
    final changes = <ImportChange>[];
    for (final change in plan.changes) {
      final unchanged = _same(change.basis, account[change.seriesId]);
      (unchanged ? changes : movedOn).add(change);
    }
    if (changes.isEmpty) {
      return ImportOutcome(backupId: backup.id, movedOn: movedOn);
    }

    final created = <int>[];
    final List<PlannedWrite> writes;
    try {
      final listIds = await _listIds(plan, changes, account, created);
      writes = [
        for (final isNew in [true, false])
          for (final c in changes)
            if (c.isNew == isNew)
              _write(c, listIds, account, plan.replaceLists),
      ];
      // Before the first write, so an import cut short by a crash can still be undone.
      await _backups.saveRecord(
        backup.id,
        ImportRecord(writes: writes, createdLists: created),
      );
    } catch (_) {
      await _deleteLists(created);
      rethrow;
    }

    onStep?.call(ImportStep.writing, 0);
    final fresh = writes.where((w) => w.isNew).toList();
    var (sent, error) = await _writer.run(
      fresh.requests,
      insertOnly: true,
      onSent: (n) => onStep?.call(ImportStep.writing, n),
    );
    if (error == null) {
      final (more, stop) = await _writer.run(
        writes.skip(fresh.length).requests,
        insertOnly: false,
        onSent: (n) => onStep?.call(ImportStep.writing, fresh.length + n),
      );
      sent += more;
      error = stop;
    }

    onStep?.call(ImportStep.checking, sent);
    return _check(backup.id, account, writes, sent, created, movedOn, error);
  }

  Future<BackupInfo> _save(AccountSnapshot account, BackupReason reason) async {
    var series = const <int, Series>{};
    try {
      series = await _knownSeries?.call() ?? series;
    } catch (e, st) {
      // Titles only make the file readable; the ids are what a restore uses.
      _logger.warning('A backup is saved without titles', e, st);
    }
    return _backups.save(account, reason: reason, series: series);
  }

  Future<Map<String, int>> _listIds(
    ImportPlan plan,
    List<ImportChange> changes,
    AccountSnapshot account,
    List<int> created,
  ) async {
    final ids = <String, int>{};
    for (final change in changes) {
      for (final name in change.lists) {
        final key = AccountSnapshot.listKey(name);
        if (ids.containsKey(key)) continue;
        var id = account.listNamed(name);
        if (id == null) {
          id = await _actions.createList(
            name,
            isPrivate: !plan.publicLists.contains(key),
          );
          created.add(id);
        }
        ids[key] = id;
      }
    }
    return ids;
  }

  static PlannedWrite _write(
    ImportChange change,
    Map<String, int> listIds,
    AccountSnapshot account,
    bool replaceLists,
  ) {
    final before = account[change.seriesId]?.listIds ?? const <int>{};
    final wanted = {
      if (!replaceLists || change.lists.isEmpty) ...before,
      for (final name in change.lists) listIds[AccountSnapshot.listKey(name)]!,
    };
    final moves = wanted.length != before.length || !wanted.containsAll(before);
    return PlannedWrite(
      seriesId: change.seriesId,
      title: change.title,
      isNew: change.isNew,
      values: change.values,
      listIds: moves ? wanted : null,
    );
  }

  Future<ImportOutcome> _check(
    String backupId,
    AccountSnapshot before,
    List<PlannedWrite> writes,
    int sent,
    List<int> createdLists,
    List<ImportChange> movedOn,
    Object? error,
  ) async {
    final AccountSnapshot after;
    try {
      after = await _reader.read();
    } catch (e, st) {
      _logger.severe('An import could not be read back', e, st);
      return ImportOutcome(
        backupId: backupId,
        added: writes.take(sent).where((w) => w.isNew).toList(),
        changed: writes.take(sent).where((w) => !w.isNew).toList(),
        failed: writes.skip(sent).toList(),
        movedOn: movedOn,
        isVerified: false,
        error: error ?? e,
      );
    }
    bool hasLanded(PlannedWrite w) => w.isIn(after[w.seriesId]);
    final landed = writes.where(hasLanded).toList();
    final failed = writes.where((w) => !hasLanded(w)).toList();
    // One the server never answered can still arrive, and one can be stored differently.
    final open = failed.where(
      (w) => error != null || !_same(before[w.seriesId], after[w.seriesId]),
    );
    try {
      await _backups.saveRecord(
        backupId,
        ImportRecord(
          writes: [
            for (final w in landed) w.withAfter(after[w.seriesId]),
            ...open,
          ],
          createdLists: createdLists,
        ),
      );
    } on TransferException catch (e, st) {
      _logger.warning('The record from before the import stays', e, st);
    }
    return ImportOutcome(
      backupId: backupId,
      added: landed.where((w) => w.isNew).toList(),
      changed: landed.where((w) => !w.isNew).toList(),
      failed: failed,
      movedOn: movedOn,
      error: error,
    );
  }

  /// Puts back what the import of [backupId] changed. An entry touched since then stays as it is.
  Future<UndoOutcome> undo(String backupId) async {
    final record = await _backups.record(backupId);
    if (record == null) throw const TransferException('import_undo_failed');
    final before = await _backups.read(backupId);
    final now = await _reader.read();
    await _save(now, BackupReason.beforeUndo);

    final remove = <int>[];
    final restore = <AccountEntry>[];
    var kept = 0;
    for (final write in record.writes) {
      final entry = now[write.seriesId];
      final old = before[write.seriesId];
      if (entry == null) {
        if (!write.isNew) kept++;
      } else if (!write.isUntouched(entry)) {
        // An import cut short leaves the entries it never reached exactly as they were.
        if (write.isNew || !entry.sameContent(old)) kept++;
      } else if (write.isNew) {
        remove.add(write.seriesId);
      } else if (old != null) {
        restore.add(old);
      }
    }

    if (remove.isNotEmpty) await _actions.deleteEntries(remove);
    await _writer.run([
      for (final old in restore)
        {
          'series_id': old.seriesId,
          ...old.values.toApi(only: EntryField.values),
          'lists': [
            for (final id in old.listIds)
              if (now.lists.containsKey(id)) id,
          ],
        },
    ], insertOnly: false);

    final after = await _reader.read();
    final failedRemovals = remove.where((id) => after[id] != null).length;
    final failedRestores = restore
        .where((old) => after[old.seriesId]?.values != old.values)
        .length;
    await _dropEmptyLists(record.createdLists, after);
    final failed = failedRemovals + failedRestores;
    if (failed == 0) await _backups.markUndone(backupId);
    return UndoOutcome(
      removed: remove.length - failedRemovals,
      restored: restore.length - failedRestores,
      kept: kept,
      failed: failed,
    );
  }

  /// A list the import made goes again, unless something is on it by now.
  Future<void> _dropEmptyLists(List<int> ids, AccountSnapshot account) {
    final used = {for (final e in account.entries.values) ...e.listIds};
    return _deleteLists([
      for (final id in ids)
        if (account.lists.containsKey(id) && !used.contains(id)) id,
    ]);
  }

  Future<void> _deleteLists(List<int> ids) async {
    for (final id in ids) {
      try {
        await _actions.deleteList(id);
      } catch (e, st) {
        _logger.warning('Could not remove an imported list', e, st);
      }
    }
  }

  static bool _same(AccountEntry? a, AccountEntry? b) =>
      a == null ? b == null : a.sameContent(b);
}
