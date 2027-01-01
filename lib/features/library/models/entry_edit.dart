import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';

/// What a user can change on an entry, and under which name the API carries it.
enum EntryEdit {
  state('state'),
  chapter('progress_chapter'),
  volume('progress_volume'),
  rating('rating'),
  priority('priority'),
  note('note'),
  removal(null);

  const EntryEdit(this.feedName);

  final String? feedName;

  static EntryEdit? named(String feedName) =>
      values.where((edit) => edit.feedName == feedName).firstOrNull;

  /// The server stores a 0 as nothing recorded, and a blank note is no note.
  Object? normalized(Object? raw) => switch (this) {
    EntryEdit.state => raw?.toString() ?? '',
    EntryEdit.note => switch (raw?.toString().trim()) {
      null || '' => null,
      final text => text,
    },
    EntryEdit.chapter ||
    EntryEdit.volume ||
    EntryEdit.rating => switch (LibraryEntry.asInt(raw)) {
      0 => null,
      final number => number,
    },
    EntryEdit.priority => ReadingPriority.parse(raw),
    EntryEdit.removal => null,
  };

  String encode(Object? raw) => jsonEncode(normalized(raw));

  Object? of(LibraryEntriesTableData entry) => switch (this) {
    EntryEdit.state => entry.state,
    EntryEdit.chapter => entry.progressChapter,
    EntryEdit.volume => entry.progressVolume,
    EntryEdit.rating => entry.rating,
    EntryEdit.priority => entry.priority,
    EntryEdit.note => entry.note,
    EntryEdit.removal => null,
  };
}

typedef EntryValues = Map<EntryEdit, Object?>;

extension EntryValuesMapping on EntryValues {
  LibraryEntriesTableCompanion toCompanion({
    Value<int?> updatedAtMs = const Value.absent(),
  }) {
    Value<T> take<T>(EntryEdit field, T Function(Object? raw) read) =>
        containsKey(field) ? Value(read(this[field])) : const Value.absent();
    return LibraryEntriesTableCompanion(
      state: take(EntryEdit.state, (raw) => raw?.toString() ?? ''),
      progressChapter: take(EntryEdit.chapter, LibraryEntry.asInt),
      progressVolume: take(EntryEdit.volume, LibraryEntry.asInt),
      rating: take(EntryEdit.rating, LibraryEntry.asInt),
      priority: take(EntryEdit.priority, ReadingPriority.parse),
      note: take(EntryEdit.note, (raw) => raw?.toString()),
      updatedAtMs: updatedAtMs,
    );
  }

  Map<String, Object?> toRequest() => {
    for (final MapEntry(:key, :value) in entries)
      ?key.feedName: switch (key) {
        EntryEdit.state ||
        EntryEdit.priority ||
        EntryEdit.note ||
        EntryEdit.removal => value,
        EntryEdit.chapter || EntryEdit.volume || EntryEdit.rating => value ?? 0,
      },
  };
}
