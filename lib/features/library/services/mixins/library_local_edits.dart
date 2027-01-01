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
}

class _UnderWay {
  _UnderWay(this.seriesId, this.fields);

  final String seriesId;
  final Set<EntryEdit> fields;
  bool overruledPage = false;
}

/// The edits a page of the change feed may not know of, made after the server read that page.
class LibraryLocalEdits {
  LibraryLocalEdits({required this.readAgain});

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
    } catch (_) {
      if (edit.overruledPage) readAgain();
      rethrow;
    } finally {
      _underWay.remove(edit);
    }
  }

  Set<EntryEdit> _overruling(String seriesId) {
    final fields = {...?_answered[seriesId]};
    for (final edit in _underWay.where((e) => e.seriesId == seriesId)) {
      fields.addAll(edit.fields);
      edit.overruledPage = true;
    }
    return fields;
  }

  /// Runs in the transaction that stores [entries], so no edit slips in between.
  Future<List<Map<String, dynamic>>> applyTo(
    List<Map<String, dynamic>> entries,
    LibraryEntriesDao dao,
  ) async {
    final out = <Map<String, dynamic>>[];
    for (final entry in entries) {
      final seriesId = entry['series_id'].toString();
      final edits = _overruling(seriesId);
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
