import 'package:drift/drift.dart' show Value;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';

/// What a user can change on an entry, and under which name the change feed carries it.
enum EntryEdit {
  state('state'),
  chapter('progress_chapter'),
  volume('progress_volume'),
  rating('rating'),
  note('note'),
  removal(null);

  const EntryEdit(this.feedName);

  final String? feedName;
}

class _UnderWay {
  _UnderWay(this.seriesId, this.fields);

  final String seriesId;
  final Set<EntryEdit> fields;

  /// The entry on the last page this edit overruled.
  Map<String, dynamic>? page;

  /// What other edits, accepted since that page was asked for, overrule on it.
  final Set<EntryEdit> accepted = {};
}

/// The edits a page of the change feed may not know of, made after the server read that page.
class LibraryLocalEdits {
  LibraryLocalEdits({required this.database, required this.readAgain});

  final AppDatabase database;

  /// Called when an edit fails after it overruled a page: that page was right after all.
  final void Function() readAgain;

  final List<_UnderWay> _underWay = [];
  final Map<String, Set<EntryEdit>> _answered = {};
  bool _overruledPage = false;

  /// Such a page is read again: it may hold what another device changed just before the edit.
  bool get overruledPage => _overruledPage;

  void startRun() => _overruledPage = false;

  /// Only an edit answered before this is sure to be in the page asked for next.
  void askForPage() => _answered.clear();

  Future<void> during(
    String seriesId,
    Set<EntryEdit> fields,
    Future<void> Function() write,
  ) async {
    final edit = _UnderWay(seriesId, fields);
    _underWay.add(edit);
    try {
      await write();
      _answered.putIfAbsent(seriesId, () => {}).addAll(fields);
      for (final other in _of(seriesId)) {
        other.accepted.addAll(fields);
      }
    } catch (_) {
      if (edit.page != null) {
        readAgain();
        await _takeFromPage(edit);
      }
      rethrow;
    } finally {
      _underWay.remove(edit);
    }
  }

  Iterable<_UnderWay> _of(String seriesId) =>
      _underWay.where((edit) => edit.seriesId == seriesId);

  Set<EntryEdit> _fields(String seriesId) => {
    ...?_answered[seriesId],
    for (final edit in _of(seriesId)) ...edit.fields,
  };

  /// Removes [edit] inside the transaction, so a newer page comes either before or after it whole.
  Future<void> _takeFromPage(_UnderWay edit) => database.transaction(() async {
    _underWay.remove(edit);
    final page = edit.page!;
    final fields = edit.fields.contains(EntryEdit.removal)
        ? EntryEdit.values.toSet()
        : {...edit.fields};
    fields
      ..removeAll(edit.accepted)
      ..removeAll(_fields(edit.seriesId));
    Value<T> take<T>(EntryEdit field, T value) =>
        fields.contains(field) ? Value(value) : const Value.absent();
    const asInt = LibraryEntry.asInt;
    await database.libraryEntriesDao.editEntry(
      edit.seriesId,
      LibraryEntriesTableCompanion(
        state: take(EntryEdit.state, page['state']?.toString() ?? ''),
        progressChapter: take(
          EntryEdit.chapter,
          asInt(page['progress_chapter']),
        ),
        progressVolume: take(EntryEdit.volume, asInt(page['progress_volume'])),
        rating: take(EntryEdit.rating, asInt(page['rating'])),
        note: take(EntryEdit.note, page['note']?.toString()),
      ),
    );
  });

  /// Runs in the transaction that stores [entries], so no edit slips in between.
  Future<List<Map<String, dynamic>>> applyTo(
    List<Map<String, dynamic>> entries,
  ) async {
    final out = <Map<String, dynamic>>[];
    for (final entry in entries) {
      final seriesId = entry['series_id'].toString();
      final edits = _fields(seriesId);
      if (edits.isEmpty) {
        out.add(entry);
        continue;
      }
      for (final edit in _of(seriesId)) {
        edit.page = entry;
        edit.accepted
          ..clear()
          ..addAll({...?_answered[seriesId]});
      }
      _overruledPage = true;
      if (edits.contains(EntryEdit.removal)) continue;
      final own = (await database.libraryEntriesDao.getEntryBySeriesId(
        seriesId,
      ))?.libraryEntry;
      out.add(own == null ? entry : {...entry, ..._kept(own, edits)});
    }
    return out;
  }

  static Map<String, dynamic> _kept(
    LibraryEntriesTableData own,
    Set<EntryEdit> edits,
  ) => {
    for (final edit in edits)
      ?edit.feedName: switch (edit) {
        EntryEdit.state => own.state,
        EntryEdit.chapter => own.progressChapter,
        EntryEdit.volume => own.progressVolume,
        EntryEdit.rating => own.rating,
        EntryEdit.note => own.note,
        EntryEdit.removal => null,
      },
    if (own.updatedAtMs case final int at)
      'updated_at': DateTime.fromMillisecondsSinceEpoch(
        at,
        isUtc: true,
      ).toIso8601String(),
  };
}
