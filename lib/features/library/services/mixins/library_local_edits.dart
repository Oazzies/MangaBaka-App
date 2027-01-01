import 'package:mangabaka_app/core/database/database.dart';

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

  static const progress = {state, chapter, volume};
}

/// The edits a page of the change feed may not know of: a page holds the library as it was when
/// the server read it, and the user goes on while it is on its way.
class LibraryLocalEdits {
  final List<(String, Set<EntryEdit>)> _underWay = [];
  final Map<String, Set<EntryEdit>> _answered = {};
  bool _overruledPage = false;

  /// Whether a page of this run lost a value to an edit. The server sends an edit made after it
  /// read that page again, but not one from another device just before, so that page has to be
  /// read again.
  bool get overruledPage => _overruledPage;

  void startRun() => _overruledPage = false;

  /// Only an edit answered before this is sure to be in the page asked for next.
  void askForPage() => _answered.clear();

  Future<T> during<T>(
    String seriesId,
    Set<EntryEdit> edits,
    Future<T> Function() write,
  ) async {
    final edit = (seriesId, edits);
    _underWay.add(edit);
    try {
      return await write();
    } finally {
      _underWay.remove(edit);
      _answered.putIfAbsent(seriesId, () => {}).addAll(edits);
    }
  }

  Set<EntryEdit> _of(String seriesId) => {
    ...?_answered[seriesId],
    for (final (id, edits) in _underWay)
      if (id == seriesId) ...edits,
  };

  /// [entries] of a page with what the user edited since as the local copy holds it, and without
  /// the ones removed since. Runs in the transaction that stores them, so no edit slips between.
  Future<List<Map<String, dynamic>>> applyTo(
    List<Map<String, dynamic>> entries,
    LibraryEntriesDao dao,
  ) async {
    final out = <Map<String, dynamic>>[];
    for (final entry in entries) {
      final seriesId = entry['series_id'].toString();
      final edits = _of(seriesId);
      if (edits.isEmpty) {
        out.add(entry);
        continue;
      }
      _overruledPage = true;
      if (edits.contains(EntryEdit.removal)) continue;
      final own = (await dao.getEntryBySeriesId(seriesId))?.libraryEntry;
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
