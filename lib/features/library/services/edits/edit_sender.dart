import 'dart:convert';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_failure.dart';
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
    required this.confirmAccount,
    required this.session,
    required this.isUnreachable,
  });

  final UnsentEdits unsent;
  final LibraryLocalEdits localEdits;
  final AuthorizedApi api;
  final Future<String?> Function() account;

  /// Throws while the session may belong to another account than the library.
  final Future<void> Function() confirmAccount;

  /// Another object after each sign-in and sign-out.
  final Object Function() session;
  final bool Function() isUnreachable;

  static final _logger = LoggingService.logger;

  /// Called for each edit that has to wait; [wasTried] when sending it failed just now.
  void Function({required bool wasTried})? onWaits;

  /// Called with the series whose waiting edits the server turned down, once the others are sent.
  void Function(List<String> seriesIds)? onRefused;

  final Map<String, Future<void>> _turns = {};

  /// Completes once the edit is accepted or waits, and throws only when the server refused it.
  /// [what] names the edit in the log and the error code.
  Future<void> edit(
    String seriesId,
    EditResolver resolve, {
    required String what,
  }) async {
    final (saved, madeFor) = await _save(seriesId, resolve);
    _logger.info('Updating $what of $seriesId: ${saved.values.keys}');
    if (saved.isWaiting) {
      onWaits?.call(wasTried: false);
      return;
    }
    try {
      final isHeldBack = await _inTurn(seriesId, () async {
        final Object session;
        try {
          session = await _confirmAccount();
          if (madeFor != null && madeFor != await account()) {
            throw AuthException(
              message: 'The library changed hands meanwhile',
              code: 'SESSION_CHANGED',
            );
          }
        } catch (_) {
          await unsent.wait(seriesId, saved.values.keys);
          rethrow;
        }
        final values = saved.isStored
            ? await unsent.beginSend(seriesId, saved.values)
            : saved.values;
        if (values == null) return true;
        if (values.isNotEmpty) await _put(seriesId, values, what, session);
        return false;
      });
      if (isHeldBack) onWaits?.call(wasTried: false);
    } catch (e, st) {
      if (saved.isStored && !EditFailure.isRefusal(e)) {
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

  /// The session the account was confirmed for.
  Future<Object> _confirmAccount() async {
    final session = this.session();
    try {
      await confirmAccount();
      return session;
    } on ApiException catch (e, st) {
      // The server's answer on the account, not on the edit.
      throw AuthException(
        message: 'The account could not be read',
        originalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _lastSave = Future.value();

  /// In the order of the calls: of two quick taps the last one has to stand. Also returns the
  /// account, null while it is not known.
  Future<(SavedEdit, String?)> _save(String seriesId, EditResolver resolve) {
    final save = _lastSave.then((_) async {
      final owner = await account();
      final saved = await unsent.save(
        seriesId,
        resolve,
        account: owner,
        isUnreachable: isUnreachable(),
      );
      return (saved, owner);
    });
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

  /// Completes when no edit is on its way for the first time.
  Future<void> get idle async {
    await _lastSave;
    await Future.wait(_turns.values.toList());
  }

  /// With [keepsRefused] the values stay unsent when the server refuses them.
  Future<void> _put(
    String seriesId,
    EntryValues values,
    String what,
    Object session, {
    bool keepsRefused = false,
  }) {
    bool isFinal(Object e) =>
        EditFailure.isRefusal(e) && (!keepsRefused || EditFailure.isGone(e));
    return localEdits.during(
      seriesId,
      values.keys.toSet(),
      isRefusal: isFinal,
      () async {
        try {
          final response = await api.send('Update $what', (client, headers) {
            // Also asked for each repeat after a 401 or 429, which takes the newest token.
            if (!identical(session, this.session())) {
              throw AuthException(
                message: 'Another session began meanwhile',
                code: 'SESSION_CHANGED',
              );
            }
            return client.put(
              Uri.parse('${LibraryConstants.baseUrl}/$seriesId'),
              headers: headers,
              body: jsonEncode(values.toRequest()),
            );
          });
          if (response.statusCode != 200) {
            throw ApiException(
              message: 'Failed to update entry $what',
              statusCode: response.statusCode,
              responseBody: response.body,
              code: 'UPDATE_${what.toUpperCase()}_FAILED',
            );
          }
        } catch (e) {
          isFinal(e)
              ? await unsent.refuse(seriesId, values)
              : await unsent.wait(
                  seriesId,
                  values.keys,
                  neverArrived: EditFailure.neverArrived(e),
                );
          rethrow;
        }
        await unsent.accept(seriesId, values);
      },
    );
  }

  Future<void>? _sending;
  Future<void>? _sendingNext;
  int _lastSync = 0;

  /// To be called when a sync ended. Never throws: what could not be sent still waits afterwards.
  Future<void> sendWaiting() {
    _lastSync = unsent.run;
    final sending = _sending;
    if (sending == null) {
      return _sending = _sendWaiting().whenComplete(() => _sending = null);
    }
    // It began before this sync ended, and passes over what only this one compared.
    return _sendingNext ??= sending.then((_) {
      _sendingNext = null;
      return _sending ??= _sendWaiting().whenComplete(() => _sending = null);
    });
  }

  Future<void> _sendWaiting() async {
    final sync = _lastSync;
    final refused = <String>[];
    try {
      final owner = await account();
      var unanswered = 0;
      for (final MapEntry(key: seriesId, value: rows)
          in (await unsent.bySeries()).entries) {
        final isMine = rows.every(
          (r) => r.account == null || r.account == owner,
        );
        if (!isMine || !rows.any((r) => r.isWaiting)) continue;
        if (!unsent.isCompared(seriesId, by: sync)) continue;
        try {
          await _inTurn(seriesId, () => _sendWaitingOf(seriesId));
        } catch (e) {
          _logger.warning('Waiting edits of $seriesId were not accepted: $e');
          if (EditFailure.isRefusal(e)) {
            if (!EditFailure.isGone(e)) refused.add(seriesId);
          } else if (e is! ApiException || ++unanswered == 3) {
            return;
          }
        }
      }
    } catch (e, st) {
      _logger.severe('Sending the waiting edits failed', e, st);
    } finally {
      if (refused.isNotEmpty) onRefused?.call(refused);
    }
  }

  /// Again until nothing is left: the user can change the entry while it is being sent. Of values
  /// turned down together only the wrong one may be, so those go out one by one.
  Future<void> _sendWaitingOf(String seriesId) async {
    final failed = <EntryEdit>{};
    var isSplit = false;
    Object? failure;
    while (true) {
      final session = await _confirmAccount();
      final values = await unsent.beginSendWaiting(
        seriesId,
        single: isSplit,
        except: failed,
      );
      if (values.isEmpty) break;
      try {
        await _put(
          seriesId,
          values,
          'waiting',
          session,
          keepsRefused: values.length > 1,
        );
      } catch (e) {
        if (!EditFailure.isTurnedDown(e) || EditFailure.isGone(e)) rethrow;
        if (values.length == 1) {
          failed.addAll(values.keys);
          if (failure == null || EditFailure.isRefusal(e)) failure = e;
        }
        isSplit = true;
      }
    }
    if (failure != null) throw failure;
  }
}
