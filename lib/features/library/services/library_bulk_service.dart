import 'dart:async';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_result.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_api.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// Bulk library writes. The local mirror catches up through the normal library sync afterwards.
class LibraryBulkService {
  static final _logger = LoggingService.logger;

  final LibraryBulkApi _api;
  final LibraryService _library;

  LibraryBulkService({
    required LibraryBulkApi api,
    required LibraryService library,
  }) : _api = api,
       _library = library;

  LibraryBulkService.forAccount({
    required ProfileAuthService Function() auth,
    required LibraryService library,
  }) : this(
         api: LibraryBulkApi(auth: auth),
         library: library,
       );

  /// Null unless the mirror just caught up, so the server's count compares with the local one.
  Future<LibraryBulkSummary?> summary(LibraryBulkFilter filter) async {
    try {
      await _library.syncLibrary();
    } catch (e, st) {
      _logger.warning(
        'Library: catch-up sync before a bulk count failed',
        e,
        st,
      );
      return null;
    }
    final status = _library.syncStatus.value;
    if (status.isSyncing || status.error != null) return null;
    if (await _library.isLibraryIncomplete()) return null;
    return _api.summary(filter);
  }

  /// Chunks of [LibraryBulkApi.maxIds], one after another; a failed chunk does not stop the rest.
  Future<LibraryBulkResult> applyToIds(
    Iterable<String> seriesIds,
    LibraryBulkChange change,
  ) async {
    final all = seriesIds.toSet();
    final byId = <int, String>{
      for (final id in all)
        if (int.tryParse(id) case final int n when n > 0) n: id,
    };
    final failed = all.difference(byId.values.toSet());
    Object? error = failed.isEmpty ? null : const FormatException('bad id');
    var conflict = false;
    var unknown = false;
    final ids = byId.keys.toList();
    for (var i = 0; i < ids.length; i += LibraryBulkApi.maxIds) {
      final chunk = ids.sublist(
        i,
        (i + LibraryBulkApi.maxIds).clamp(0, ids.length),
      );
      try {
        await _api.sendIds(chunk, change);
      } catch (e, st) {
        _logger.warning('Library: bulk chunk of ${chunk.length} failed', e, st);
        error ??= e;
        conflict = conflict || _isConflict(e);
        unknown = unknown || !_refused(e);
        failed.addAll(chunk.map((n) => byId[n]!));
      }
    }
    final succeeded = all.length - failed.length;
    if (succeeded > 0 || conflict || unknown) _sync();
    return LibraryBulkResult(
      total: all.length,
      succeeded: succeeded,
      failedIds: failed,
      error: error,
      conflict: conflict,
    );
  }

  Future<LibraryBulkResult> applyToFilter(
    LibraryBulkFilter filter,
    int expectedCount,
    FilterableBulkChange change,
  ) async {
    try {
      await _api.sendFilter(filter, expectedCount, change);
      _sync();
      return LibraryBulkResult(total: expectedCount, succeeded: expectedCount);
    } catch (e, st) {
      _logger.warning('Library: bulk filter change failed', e, st);
      final conflict = _isConflict(e);
      if (conflict || !_refused(e)) _sync();
      return LibraryBulkResult(
        total: expectedCount,
        succeeded: 0,
        error: e,
        conflict: conflict,
      );
    }
  }

  static bool _isConflict(Object e) => e is ApiException && e.statusCode == 409;

  // Only a definite refusal wrote nothing; a timeout or a 5xx may have written.
  static bool _refused(Object e) =>
      (e is ApiException && e.statusCode >= 400 && e.statusCode < 500) ||
      e is AuthException ||
      e is SessionExpiredException ||
      e is ArgumentError;

  void _sync() {
    unawaited(
      _library.syncLibrary().catchError((Object e, StackTrace st) {
        // The library's own status banner reports sync failures.
        _logger.warning('Library: sync after bulk change failed', e, st);
      }),
    );
  }
}
