import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/database/database.dart' as db;
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_batch_add_result.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/library_batch_add.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_local_edits.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_sync_mixin.dart';

part 'library_crud_batch_part.dart';
part 'library_crud_progress_part.dart';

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
  }) => localEdits.during(
    seriesId,
    // Completing can move the progress along.
    state == 'completed' ? EntryEdit.progress : const {EntryEdit.state},
    () => _updateState(
      seriesId,
      state,
      totalChapters: totalChapters,
      totalVolumes: totalVolumes,
      completeChapters: completeChapters,
      completeVolumes: completeVolumes,
    ),
  );

  Future<void> _updateState(
    String seriesId,
    String state, {
    int? totalChapters,
    int? totalVolumes,
    bool? completeChapters,
    bool? completeVolumes,
  }) async {
    logger.info('Updating library entry state for $seriesId to: $state');
    int? autoProgressChapter;
    int? autoProgressVolume;
    if (state == 'completed') {
      final mode = SettingsManager().autoCompleteChapterProgress;
      final shouldCompleteChapters =
          completeChapters ?? (mode == AutoCompleteProgressMode.always);
      final shouldCompleteVolumes =
          completeVolumes ?? (mode == AutoCompleteProgressMode.always);

      if (shouldCompleteChapters || shouldCompleteVolumes) {
        final existing = await database.libraryEntriesDao.getEntryBySeriesId(
          seriesId,
        );
        if (shouldCompleteChapters) {
          final resolvedTotal =
              totalChapters ??
              int.tryParse(existing?.series.totalChapters ?? '');
          final currentProgress = existing?.libraryEntry.progressChapter ?? 0;
          if (resolvedTotal != null &&
              resolvedTotal > 0 &&
              currentProgress < resolvedTotal) {
            autoProgressChapter = resolvedTotal;
          }
        }
        if (shouldCompleteVolumes) {
          final resolvedVolumes =
              totalVolumes ?? int.tryParse(existing?.series.finalVolume ?? '');
          final currentVolume = existing?.libraryEntry.progressVolume ?? 0;
          if (resolvedVolumes != null &&
              resolvedVolumes > 0 &&
              currentVolume < resolvedVolumes) {
            autoProgressVolume = resolvedVolumes;
          }
        }
      }
    }

    final url = Uri.parse('${LibraryConstants.baseUrl}/$seriesId');
    try {
      final body = <String, dynamic>{
        'state': state,
        'progress_chapter': ?autoProgressChapter,
        'progress_volume': ?autoProgressVolume,
      };
      final response = await _sendAuthorized(
        'Update state',
        (client, headers) =>
            client.put(url, headers: headers, body: jsonEncode(body)),
      );

      if (response.statusCode != 200) {
        logger.severe(
          'Failed to update entry state for $seriesId. Status: ${response.statusCode}',
        );
        throw ApiException(
          message: 'Failed to update entry state',
          statusCode: response.statusCode,
          responseBody: response.body,
          code: 'UPDATE_STATE_FAILED',
        );
      }

      await database.libraryEntriesDao.updateEntryState(
        seriesId,
        state,
        progressChapter: autoProgressChapter,
        progressVolume: autoProgressVolume,
      );
      logger.info('Successfully updated state for $seriesId to $state in DB');
    } catch (e, st) {
      _rethrowAsAppException(e, st, seriesId, 'update entry state');
    }
  }

  Future<void> updateLibraryEntryRating(String seriesId, int rating) =>
      localEdits.during(seriesId, const {
        EntryEdit.rating,
      }, () => _updateLibraryEntryRatingImpl(this, seriesId, rating));

  Future<void> updateLibraryEntryNote(String seriesId, String? note) =>
      localEdits.during(seriesId, const {
        EntryEdit.note,
      }, () => _updateLibraryEntryNoteImpl(this, seriesId, note));

  /// Skipped once a later update (rapid +1 taps) has overwritten this one's write.
  Future<void> _rollbackProgress(
    String seriesId,
    db.LibraryEntryWithSeries? snapshot, {
    int? wroteChapter,
    int? wroteVolume,
    String? wroteState,
  }) => _rollbackProgressImpl(
    this,
    seriesId,
    snapshot,
    wroteChapter: wroteChapter,
    wroteVolume: wroteVolume,
    wroteState: wroteState,
  );

  final Map<String, Future<void>> _progressWrites = {};

  /// Writes for one series go out one at a time: rapid +1 taps send absolute values, and two
  /// requests in flight can land out of order and leave the server behind the local copy.
  Future<void> updateLibraryEntryProgress(
    String seriesId, {
    int? progressChapter,
    int? progressVolume,
  }) {
    final previous = _progressWrites[seriesId] ?? Future<void>.value();
    final canComplete =
        SettingsManager().autoCompleteSeriesStatus ==
        AutoCompleteProgressMode.always;
    final edits = {
      if (canComplete) ...EntryEdit.progress,
      if (progressChapter != null) EntryEdit.chapter,
      if (progressVolume != null) EntryEdit.volume,
    };
    final run = previous.then(
      (_) => localEdits.during(
        seriesId,
        edits,
        () => _updateLibraryEntryProgressImpl(
          this,
          seriesId,
          progressChapter: progressChapter,
          progressVolume: progressVolume,
        ),
      ),
    );
    final settled = run.then<void>((_) {}, onError: (Object _) {});
    _progressWrites[seriesId] = settled;
    settled.whenComplete(() {
      if (identical(_progressWrites[seriesId], settled)) {
        _progressWrites.remove(seriesId);
      }
    });
    return run;
  }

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
