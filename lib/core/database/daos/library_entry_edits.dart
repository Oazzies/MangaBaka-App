import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/database/database.dart';

Value<int?> _now() => Value(DateTime.now().millisecondsSinceEpoch);

/// Each edit stamps the entry as updated now; [restoreProgress] puts the stamp back with the rest.
extension LibraryEntryEdits on LibraryEntriesDao {
  Future<void> updateEntryState(
    String seriesId,
    String newState, {
    int? progressChapter,
    int? progressVolume,
  }) => editEntry(
    seriesId,
    LibraryEntriesTableCompanion(
      state: Value(newState),
      progressChapter: Value.absentIfNull(progressChapter),
      progressVolume: Value.absentIfNull(progressVolume),
      updatedAtMs: _now(),
    ),
  );

  Future<void> updateEntryRating(String seriesId, int newRating) => editEntry(
    seriesId,
    LibraryEntriesTableCompanion(rating: Value(newRating), updatedAtMs: _now()),
  );

  Future<void> updateEntryNote(String seriesId, String? newNote) => editEntry(
    seriesId,
    LibraryEntriesTableCompanion(note: Value(newNote), updatedAtMs: _now()),
  );

  Future<void> updateEntryProgress(
    String seriesId, {
    int? progressChapter,
    int? progressVolume,
  }) => editEntry(
    seriesId,
    LibraryEntriesTableCompanion(
      progressChapter: Value.absentIfNull(progressChapter),
      progressVolume: Value.absentIfNull(progressVolume),
      updatedAtMs: _now(),
    ),
  );

  Future<void> restoreProgress(
    String seriesId,
    LibraryEntriesTableData from, {
    required bool withChapter,
    required bool withVolume,
    required bool withState,
  }) => editEntry(
    seriesId,
    LibraryEntriesTableCompanion(
      state: withState ? Value(from.state) : const Value.absent(),
      progressChapter: withChapter
          ? Value(from.progressChapter)
          : const Value.absent(),
      progressVolume: withVolume
          ? Value(from.progressVolume)
          : const Value.absent(),
      updatedAtMs: Value(from.updatedAtMs),
    ),
  );
}
