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
    required this.confirmAccount,
    required this.isUnreachable,
  });

  final UnsentEdits unsent;
  final LibraryLocalEdits localEdits;
  final AuthorizedApi api;
  final Future<String?> Function() account;

  /// Throws while the session may belong to another account than the library.
  final Future<void> Function() confirmAccount;
  final bool Function() isUnreachable;

  static final _logger = LoggingService.logger;

  /// Called for each edit that has to wait; [wasTried] when sending it failed just now.
  void Function({required bool wasTried})? onWaits;

  /// Called with the series whose waiting edits the server turned down, once the others are sent.
  void Function(List<String> seriesIds)? onRefused;

  final Map<String, Future<void>> _turns = {};

  /// A verdict on the edit itself. Anything else, as a 403 of a firewall, says nothing of it.
  static bool isRefusal(Object error) =>
      error is ApiException &&
      const {400, 404, 409, 422}.contains(error.statusCode);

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
        try {
          await _confirmAccount();
        } catch (_) {
          await unsent.wait(seriesId, saved.values.keys);
          rethrow;
        }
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

  Future<void> _confirmAccount() async {
    try {
      await confirmAccount();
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

  /// Completes when no edit is on its way for the first time.
  Future<void> get idle async {
    await _lastSave;
    await Future.wait(_turns.values.toList());
  }

  /// With [keepsRefused] the values stay unsent when the server refuses them.
  Future<void> _put(
    String seriesId,
    EntryValues values,
    String what, {
    bool keepsRefused = false,
  }) {
    bool isFinal(Object e) => isRefusal(e) && (!keepsRefused || _isGone(e));
    return localEdits.during(
      seriesId,
      values.keys.toSet(),
      isRefusal: isFinal,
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
          isFinal(e)
              ? await unsent.refuse(seriesId, values)
              : await unsent.wait(seriesId, values.keys);
          rethrow;
        }
        await unsent.accept(seriesId, values);
      },
    );
  }

  /// The entry left the account, and the next sync takes it from the device.
  static bool _isGone(Object e) => e is ApiException && e.statusCode == 404;

  Future<void>? _sending;

  /// Never throws: what could not be sent still waits afterwards.
  Future<void> sendWaiting() =>
      _sending ??= _sendWaiting().whenComplete(() => _sending = null);

  Future<void> _sendWaiting() async {
    final sync = unsent.run;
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
          if (isRefusal(e)) {
            if (!_isGone(e)) refused.add(seriesId);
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
      await _confirmAccount();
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
          keepsRefused: values.length > 1,
        );
      } catch (e) {
        if (!_isTurnedDown(e) || _isGone(e)) rethrow;
        if (values.length == 1) {
          failed.addAll(values.keys);
          if (failure == null || isRefusal(e)) failure = e;
        }
        isSplit = true;
      }
    }
    if (failure != null) throw failure;
  }

  /// By the server or something before it, and not for being busy.
  static bool _isTurnedDown(Object e) =>
      e is ApiException &&
      e.statusCode < 500 &&
      e.statusCode != 408 &&
      e.statusCode != 429;
}
