import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/edits/completing_edits.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_failure.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_sender.dart';
import 'package:mangabaka_app/features/library/services/edits/unsent_edits.dart';

/// Edits made away from the app, which may not have synced for weeks: each is sent only once the
/// account was asked what it holds now.
class CheckedEdits {
  CheckedEdits({
    required this.database,
    required this.sender,
    required this.unsent,
    required this.api,
  });

  final AppDatabase database;
  final EditSender sender;
  final UnsentEdits unsent;
  final AuthorizedApi api;

  static final _logger = LoggingService.logger;

  /// Never lowers a number, here or in the account. Completes once it is sent, waits or was
  /// refused, and throws only when it could not be saved.
  Future<void> raiseProgress(
    String seriesId, {
    int? chapter,
    int? volume,
  }) async {
    final checking = <(String, EntryEdit)>{};
    var waits = false;
    try {
      final held = await sender.hold(seriesId, (held) {
        final entry = held?.libraryEntry;
        final isRaised =
            (chapter ?? 0) > (entry?.progressChapter ?? 0) ||
            (volume ?? 0) > (entry?.progressVolume ?? 0);
        if (entry == null || !isRaised) return const {};
        final values = progressEdit(held, chapter: chapter, volume: volume);
        checking.addAll([for (final field in values.keys) (seriesId, field)]);
        unsent.checking.addAll(checking);
        return values;
      });
      if (held.isEmpty) return;
      _logger.info('Raising the progress of $seriesId: ${held.keys}');
      waits = !await sender.turns.run(
        seriesId,
        () => _send(seriesId, held.keys.toSet()),
      );
    } finally {
      unsent.checking.removeAll(checking);
      if (waits) sender.onWaits?.call(wasTried: true);
    }
  }

  /// Returns whether the account has them now, or refused them.
  Future<bool> _send(String seriesId, Set<EntryEdit> fields) async {
    try {
      await _compare(seriesId, fields);
    } catch (e) {
      _logger.warning('The progress of $seriesId waits to be compared: $e');
      return false;
    }
    try {
      await sender.sendWaitingOf(
        seriesId,
        except: EntryEdit.values.toSet().difference(fields),
      );
    } catch (e) {
      _logger.warning('The progress of $seriesId was not accepted: $e');
      if (!EditFailure.isRefusal(e)) return false;
      if (!EditFailure.isGone(e)) sender.onRefused?.call([seriesId]);
    }
    return true;
  }

  Future<void> _compare(String seriesId, Set<EntryEdit> fields) async {
    await sender.confirmAccount();
    final website = await _lookUp(seriesId);
    await database.transaction(() async {
      final rows = [
        for (final row in await database.unsentEditsDao.forSeries(seriesId))
          if (fields.contains(EntryEdit.named(row.field))) row,
      ];
      if (rows.isEmpty) return;
      // The answer has no dates. Without one the entry would end up undated.
      final updatedAtMs = rows.first.baseUpdatedAtMs;
      final kept = await unsent.settle(rows, {
        ...website,
        if (updatedAtMs != null)
          'updated_at': DateTime.fromMillisecondsSinceEpoch(
            updatedAtMs,
            isUtc: true,
          ).toIso8601String(),
      });
      final taken = {
        for (final row in rows)
          if (!kept.containsKey(row.field))
            EntryEdit.named(row.field)!: website[row.field],
      };
      if (taken.isEmpty) return;
      final isSettled = (await unsent.fieldsOf(seriesId)).isEmpty;
      await database.libraryEntriesDao.editEntry(
        seriesId,
        taken.toCompanion(
          updatedAtMs: isSettled ? Value(updatedAtMs) : const Value.absent(),
        ),
      );
    });
  }

  Future<Map<String, dynamic>> _lookUp(String seriesId) async {
    final response = await api.send(
      'Look up library entry',
      (client, headers) => client.get(
        Uri.parse('${LibraryConstants.baseUrl}/$seriesId'),
        headers: headers,
      ),
      json: false,
    );
    if (response.statusCode != 200) {
      throw ApiException(
        message: 'Failed to look up the entry',
        statusCode: response.statusCode,
      );
    }
    try {
      final body = jsonDecode(response.body);
      return ((body as Map)['data'] as Map).cast<String, dynamic>();
    } catch (e, st) {
      throw ParseException(
        message: 'The entry could not be read',
        originalError: e,
        stackTrace: st,
      );
    }
  }
}
