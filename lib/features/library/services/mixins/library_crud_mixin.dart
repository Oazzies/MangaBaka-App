import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/library_batch_add_result.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/edits/completing_edits.dart';
import 'package:mangabaka_app/features/library/services/library_batch_add.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';

part 'library_crud_batch_part.dart';

mixin LibraryCrudMixin on LibraryServiceBase {
  Future<http.Response> _sendAuthorized(
    String description,
    AuthorizedRequest request, {
    bool json = true,
  }) => authorizedApi.send(description, request, json: json);

  Never _rethrowAsAppException(
    Object e,
    StackTrace st,
    String seriesId,
    String operation,
  ) {
    logger.severe('$operation failed for $seriesId', e, st);
    if (e is AppException) throw e;
    throw AppError(
      message: 'Failed to $operation',
      originalError: e,
      stackTrace: st,
    );
  }

  Future<void> updateLibraryEntryState(
    String seriesId,
    String state, {
    int? totalChapters,
    int? totalVolumes,
    bool? completeChapters,
    bool? completeVolumes,
  }) => editSender.edit(
    seriesId,
    (held) => stateEdit(
      held,
      state,
      totalChapters: totalChapters,
      totalVolumes: totalVolumes,
      completeChapters: completeChapters,
      completeVolumes: completeVolumes,
    ),
    what: 'state',
  );

  Future<void> updateLibraryEntryRating(String seriesId, int rating) =>
      editSender.edit(
        seriesId,
        (_) => {EntryEdit.rating: rating},
        what: 'rating',
      );

  Future<void> updateLibraryEntryPriority(
    String seriesId,
    ReadingPriority priority,
  ) => editSender.edit(
    seriesId,
    (_) => {EntryEdit.priority: priority.value},
    what: 'priority',
  );

  Future<void> updateLibraryEntryNote(String seriesId, String? note) =>
      editSender.edit(
        seriesId,
        (_) => {EntryEdit.note: EntryEdit.note.normalized(note)},
        what: 'note',
      );

  Future<void> updateLibraryEntryProgress(
    String seriesId, {
    int? progressChapter,
    int? progressVolume,
  }) => editSender.edit(
    seriesId,
    (held) =>
        progressEdit(held, chapter: progressChapter, volume: progressVolume),
    what: 'progress',
  );

  /// For a +1 made away from the app, as on the home screen widget.
  Future<void> raiseLibraryEntryProgress(
    String seriesId, {
    int? chapter,
    int? volume,
  }) => checkedEdits.raiseProgress(seriesId, chapter: chapter, volume: volume);

  Future<void> createLibraryEntry(String seriesId, String state) =>
      _createLibraryEntryImpl(this, seriesId, state);

  /// Most entries the batch endpoint takes in one request.
  static const int batchLimit = 100;

  /// Each chunk of up to [batchLimit] is atomic. Throws only when nothing was accepted.
  Future<LibraryBatchAddResult> createLibraryEntriesBatch(
    List<String> seriesIds,
    String state,
  ) async {
    LibraryBatchAddResult result = const LibraryBatchAddResult();
    try {
      result = await addLibraryEntriesInBatches(
        api: authorizedApi,
        logger: logger as Logger,
        seriesIds: seriesIds,
        state: state,
        chunkSize: batchLimit,
      );
      return result;
    } catch (e, st) {
      _rethrowAsAppException(e, st, 'batch', 'batch add to library');
    } finally {
      if (result.anyAccepted) {
        try {
          await syncLibrary();
        } catch (e) {
          logger.warning('Sync after batch add failed: $e');
        }
      }
    }
  }

  Future<void> deleteEntry(String seriesId) => localEdits.during(
    seriesId,
    const {EntryEdit.removal},
    () => _deleteEntryImpl(this, seriesId),
  );

  Future<void> clearLibrary() => _clearLibraryImpl(this);
}
