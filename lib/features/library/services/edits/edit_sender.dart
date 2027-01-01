import 'dart:convert';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/edits/unsent_edits.dart';
import 'package:mangabaka_app/features/library/services/mixins/library_local_edits.dart';

/// Saves an edit on the device, then sends it. One the server could not be asked about waits for
/// [sendWaiting], which follows a library sync: that compares it with the website first.
class EditSender {
  EditSender({
    required this.unsent,
    required this.localEdits,
    required this.api,
    required this.account,
    required this.isUnreachable,
  });

  final UnsentEdits unsent;
  final LibraryLocalEdits localEdits;
  final AuthorizedApi api;
  final Future<String?> Function() account;
  final bool Function() isUnreachable;

  static final _logger = LoggingService.logger;

  /// Called for each edit that has to wait; [wasTried] when sending it failed just now.
  void Function({required bool wasTried})? onWaits;

  /// Called when the server turned down an edit that had been waiting.
  void Function(String seriesId)? onRefused;

  final Map<String, Future<void>> _turns = {};

  /// False when the server gave no verdict on the edit itself: offline, down, busy or signed out.
  static bool isRefusal(Object error) => switch (error) {
    NetworkException() || AuthException() || SessionExpiredException() => false,
    ApiException(:final statusCode) =>
      statusCode < 500 && statusCode != 408 && statusCode != 429,
    _ => true,
  };

  /// Completes once the edit is accepted or waits, and throws only when the server refused it.
  /// [what] names the edit in the log and the error code.
  Future<void> edit(
    String seriesId,
    EditResolver resolve, {
    required String what,
  }) async {
    final saved = await _save(seriesId, resolve);
    _logger.info('Updating $what of $seriesId: ${saved.values.keys}');
    if (saved.isWaiting) {
      onWaits?.call(wasTried: false);
      return;
    }
    try {
      final isHeldBack = await _inTurn(seriesId, () async {
        final values = saved.isStored
            ? await unsent.beginSend(seriesId, saved.values)
            : saved.values;
        if (values == null) return true;
        if (values.isNotEmpty) await _put(seriesId, values, what);
        return false;
      });
      if (isHeldBack) onWaits?.call(wasTried: false);
    } catch (e, st) {
      if (saved.isStored && !isRefusal(e)) {
        _logger.warning('The $what of $seriesId waits to be sent: $e');
        onWaits?.call(wasTried: true);
        return;
      }
      _logger.severe('Updating $what failed for $seriesId', e, st);
      if (e is AppException) rethrow;
      throw AppError(
        message: 'Failed to update entry $what',
        originalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _lastSave = Future.value();

  /// In the order of the calls: of two quick taps the last one has to stand.
  Future<SavedEdit> _save(String seriesId, EditResolver resolve) {
    final save = _lastSave.then(
      (_) async => unsent.save(
        seriesId,
        resolve,
        account: await account(),
        isUnreachable: isUnreachable(),
      ),
    );
    _lastSave = save.then<void>((_) {}, onError: (Object _) {});
    return save;
  }

  /// Writes for one series go out one at a time: they carry absolute values, and two requests in
  /// flight can land out of order and leave the server behind the local copy.
  Future<T> _inTurn<T>(String seriesId, Future<T> Function() send) {
    final previous = _turns[seriesId] ?? Future<void>.value();
    final run = previous.then((_) => send());
    final settled = run.then<void>((_) {}, onError: (Object _) {});
    _turns[seriesId] = settled;
    settled.whenComplete(() {
      if (identical(_turns[seriesId], settled)) _turns.remove(seriesId);
    });
    return run;
  }

  Future<void> _put(String seriesId, EntryValues values, String what) =>
      localEdits.during(
        seriesId,
        values.keys.toSet(),
        isRefusal: isRefusal,
        () async {
          try {
            final response = await api.send(
              'Update $what',
              (client, headers) => client.put(
                Uri.parse('${LibraryConstants.baseUrl}/$seriesId'),
                headers: headers,
                body: jsonEncode(values.toRequest()),
              ),
            );
            if (response.statusCode != 200) {
              throw ApiException(
                message: 'Failed to update entry $what',
                statusCode: response.statusCode,
                responseBody: response.body,
                code: 'UPDATE_${what.toUpperCase()}_FAILED',
              );
            }
          } catch (e) {
            isRefusal(e)
                ? await unsent.refuse(seriesId, values)
                : await unsent.wait(seriesId, values.keys);
            rethrow;
          }
          await unsent.accept(seriesId, values);
        },
      );

  Future<void>? _sending;

  /// Never throws: what could not be sent still waits afterwards.
  Future<void> sendWaiting() =>
      _sending ??= _sendWaiting().whenComplete(() => _sending = null);

  Future<void> _sendWaiting() async {
    try {
      final owner = await account();
      var unanswered = 0;
      for (final MapEntry(key: seriesId, value: rows)
          in (await unsent.bySeries()).entries) {
        final isMine = rows.every(
          (r) => r.account == null || r.account == owner,
        );
        if (!isMine || !rows.any((r) => r.isWaiting)) continue;
        try {
          await _inTurn(seriesId, () => _sendWaitingOf(seriesId));
        } catch (e) {
          _logger.warning('Waiting edits of $seriesId were not accepted: $e');
          if (isRefusal(e)) {
            // The entry is gone from the account, and the next sync takes it from the device.
            final isGone = e is ApiException && e.statusCode == 404;
            if (!isGone) onRefused?.call(seriesId);
          } else if (e is! ApiException || ++unanswered == 3) {
            return;
          }
        }
      }
    } catch (e, st) {
      _logger.severe('Sending the waiting edits failed', e, st);
    }
  }

  /// Again until nothing is left: the user can change the entry while it is being sent.
  Future<void> _sendWaitingOf(String seriesId) async {
    while (true) {
      final values = await unsent.beginSendWaiting(seriesId);
      if (values.isEmpty) return;
      await _put(seriesId, values, 'waiting');
    }
  }
}
