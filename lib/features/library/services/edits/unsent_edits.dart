import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_clash.dart';

/// What to change on an entry, given the entry as the device holds it.
typedef EditResolver = EntryValues Function(LibraryEntryWithSeries? held);

class SavedEdit {
  final EntryValues values;

  /// False for a series the device holds no entry of: there is nothing to keep the edit with.
  final bool isStored;

  /// Behind edits that have to be compared with the website before they go out.
  final bool isWaiting;

  const SavedEdit(
    this.values, {
    required this.isStored,
    required this.isWaiting,
  });
}

/// Keeps each edit on the device until the server accepted it: the entry shows the new value, and a
/// row beside it remembers what the server held.
class UnsentEdits {
  UnsentEdits(this._database);

  final AppDatabase _database;

  UnsentEditsDao get _dao => _database.unsentEditsDao;

  int _run = 0;
  final Map<String, int> _waitsSince = {};

  /// Saved as waiting, but only until the account was asked: not to be shown as waiting.
  final Set<(String, EntryEdit)> checking = {};

  /// The library sync that started last.
  int get run => _run;

  void startRun() => _run++;

  /// Whether sync [by] compared the waiting edits of the series with the website. It may have read
  /// the entry before an edit that began to wait while it ran.
  bool isCompared(String seriesId, {required int by}) =>
      (_waitsSince[seriesId] ?? -1) < by;

  Future<SavedEdit> save(
    String seriesId,
    EditResolver resolve, {
    required String? account,
    required bool isUnreachable,
  }) => _database.transaction(() async {
    final held = await _database.libraryEntriesDao.getEntryBySeriesId(seriesId);
    final values = resolve(held);
    if (held == null || values.isEmpty) {
      return SavedEdit(values, isStored: false, isWaiting: false);
    }
    final entry = held.libraryEntry;
    final rows = await _rows(seriesId);
    final waited = rows.values.any((r) => r.isWaiting);
    final isWaiting = isUnreachable || waited;
    if (isWaiting && !waited) _waitsSince[seriesId] = _run;
    final now = DateTime.now().millisecondsSinceEpoch;
    await _database.libraryEntriesDao.editEntry(
      seriesId,
      values.toCompanion(updatedAtMs: Value(now)),
    );
    for (final MapEntry(key: field, :value) in values.entries) {
      final row = rows[field];
      await _dao.save(
        UnsentEditsTableCompanion.insert(
          seriesId: seriesId,
          field: field.feedName!,
          value: field.encode(value),
          base: row?.base ?? field.encode(field.of(entry)),
          sent: Value(row?.sent),
          editedAtMs: now,
          baseUpdatedAtMs: Value(
            rows.isEmpty
                ? entry.updatedAtMs
                : rows.values.first.baseUpdatedAtMs,
          ),
          isWaiting: Value(isWaiting),
          account: Value(account),
        ),
      );
    }
    return SavedEdit(values, isStored: true, isWaiting: isWaiting);
  });

  /// The part of [values] to send now: an edit dropped since, as on sign-out, is not. Null once an
  /// earlier edit of the series had to wait, and these wait with it.
  Future<EntryValues?> beginSend(String seriesId, EntryValues values) =>
      _database.transaction(() async {
        final rows = await _rows(seriesId);
        if (rows.values.any((r) => r.isWaiting)) {
          await wait(seriesId, values.keys);
          return null;
        }
        final left = {
          for (final MapEntry(:key, :value) in values.entries)
            if (rows.containsKey(key)) key: value,
        };
        await _markSent(seriesId, left);
        return left;
      });

  /// The waiting values of the series that differ from what the server holds, or a [single] one.
  Future<EntryValues> beginSendWaiting(
    String seriesId, {
    bool single = false,
    Set<EntryEdit> except = const {},
  }) => _database.transaction(() async {
    final entry = await _database.libraryEntriesDao.getEntryBySeriesId(
      seriesId,
    );
    if (entry == null) return {};
    final rows = await _rows(seriesId);
    final (setBack, changed) = (<String>[], <EntryEdit, Object?>{});
    for (final MapEntry(key: field, value: row) in rows.entries) {
      if (!row.isWaiting || except.contains(field)) continue;
      if (row.value == row.base) {
        setBack.add(row.field);
      } else if (!single || changed.isEmpty) {
        changed[field] = jsonDecode(row.value);
      }
    }
    await _dao.remove(seriesId, setBack);
    if (setBack.isNotEmpty && setBack.length == rows.length) {
      await _database.libraryEntriesDao.editEntry(
        seriesId,
        LibraryEntriesTableCompanion(
          updatedAtMs: Value(rows.values.first.baseUpdatedAtMs),
        ),
      );
    }
    await _markSent(seriesId, changed);
    return changed;
  });

  Future<void> _markSent(String seriesId, EntryValues values) async {
    for (final MapEntry(key: field, :value) in values.entries) {
      await _dao.change(seriesId, [
        field.feedName!,
      ], UnsentEditsTableCompanion(sent: Value(field.encode(value))));
    }
  }

  /// With [neverArrived] the same value on the website is somebody else's doing.
  Future<void> wait(
    String seriesId,
    Iterable<EntryEdit> fields, {
    bool neverArrived = false,
  }) {
    _waitsSince[seriesId] = _run;
    return _dao.change(
      seriesId,
      [for (final field in fields) ?field.feedName],
      UnsentEditsTableCompanion(
        isWaiting: const Value(true),
        sent: neverArrived ? const Value(null) : const Value.absent(),
      ),
    );
  }

  /// A value edited again meanwhile stays unsent, now on top of the accepted one.
  Future<void> accept(String seriesId, EntryValues values) =>
      _database.transaction(() async {
        final rows = await _rows(seriesId);
        for (final MapEntry(key: field, :value) in values.entries) {
          final accepted = field.encode(value);
          if (rows[field]?.value == accepted) {
            await _dao.remove(seriesId, [field.feedName!]);
          } else {
            await _dao.change(
              seriesId,
              [field.feedName!],
              UnsentEditsTableCompanion(
                base: Value(accepted),
                sent: const Value(null),
                baseUpdatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
              ),
            );
          }
        }
      });

  /// Shows what the server holds again, except where a later edit or a sync already took over.
  Future<void> refuse(String seriesId, EntryValues values) =>
      _database.transaction(() async {
        final rows = await _rows(seriesId);
        final entry = (await _database.libraryEntriesDao.getEntryBySeriesId(
          seriesId,
        ))?.libraryEntry;
        final back = <EntryEdit, Object?>{};
        int? updatedAtMs;
        for (final MapEntry(key: field, :value) in values.entries) {
          final row = rows[field];
          if (row == null || row.value != field.encode(value)) continue;
          rows.remove(field);
          updatedAtMs = row.baseUpdatedAtMs;
          if (entry != null && field.encode(field.of(entry)) == row.value) {
            back[field] = jsonDecode(row.base);
          }
        }
        await _dao.remove(seriesId, [
          for (final field in values.keys)
            if (!rows.containsKey(field)) ?field.feedName,
        ]);
        if (back.isEmpty) return;
        await _database.libraryEntriesDao.editEntry(
          seriesId,
          back.toCompanion(
            updatedAtMs: rows.isEmpty
                ? Value(updatedAtMs)
                : const Value.absent(),
          ),
        );
      });

  Future<Set<EntryEdit>> fieldsOf(String seriesId) async =>
      (await _rows(seriesId)).keys.toSet();

  Future<Map<String, List<UnsentEditsTableData>>> bySeries() async {
    final out = <String, List<UnsentEditsTableData>>{};
    for (final row in await _dao.all()) {
      (out[row.seriesId] ??= []).add(row);
    }
    return out;
  }

  /// Compares the unsent [rows] of an entry with that entry as the website holds it, and returns
  /// the fields, under their feed names, on which the edit stands.
  Future<Map<String, Object?>> settle(
    List<UnsentEditsTableData> rows,
    Map<String, dynamic> website,
  ) async {
    final updatedAtMs = DateTime.tryParse(
      '${website['updated_at']}',
    )?.millisecondsSinceEpoch;
    final kept = <String, Object?>{};
    var editedAtMs = 0;
    for (final row in rows) {
      final field = EntryEdit.named(row.field);
      if (field == null) continue;
      final held = field.encode(website[row.field]);
      // Set back, and no sign that the value in between arrived: nothing stands against the website.
      final isSetBack = row.value == row.base && held != row.sent;
      var value = isSetBack ? held : row.value;
      if (held != row.base && held != row.sent && held != value) {
        value = field.encode(
          settleClash(
            field,
            own: jsonDecode(value),
            website: jsonDecode(held),
            isWebsiteNewer: (updatedAtMs ?? 0) > row.editedAtMs,
          ),
        );
      }
      if (value == held) {
        await _dao.remove(row.seriesId, [row.field]);
        continue;
      }
      await _dao.change(
        row.seriesId,
        [row.field],
        UnsentEditsTableCompanion(
          value: Value(value),
          base: Value(held),
          baseUpdatedAtMs: Value(updatedAtMs),
          // One on its way still carries the value from before it was settled.
          isWaiting: Value(row.isWaiting || value != row.value),
        ),
      );
      kept[row.field] = jsonDecode(value);
      if (row.editedAtMs > editedAtMs) editedAtMs = row.editedAtMs;
    }
    if (kept.isEmpty) return kept;
    final stamp = DateTime.fromMillisecondsSinceEpoch(editedAtMs, isUtc: true);
    return {...kept, 'updated_at': stamp.toIso8601String()};
  }

  Future<Map<EntryEdit, UnsentEditsTableData>> _rows(String seriesId) async => {
    for (final row in await _dao.forSeries(seriesId))
      ?EntryEdit.named(row.field): row,
  };
}
