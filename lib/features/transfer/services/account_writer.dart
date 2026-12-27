import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/library_write_api.dart';

typedef BatchSender =
    Future<void> Function(
      List<Map<String, Object?>> entries, {
      required bool insertOnly,
    });

/// Sends writes in batches. Whether they landed is for the caller to read back.
class AccountWriter {
  AccountWriter(this._send, {Future<void> Function(Duration)? pause})
    : _pause = pause ?? Future<void>.delayed;

  static const int _attempts = 3;
  static final _logger = LoggingService.logger;

  final BatchSender _send;
  final Future<void> Function(Duration) _pause;

  /// How many went out, and the error that stopped it, if any. An entry the server refuses is left
  /// out without holding up the rest.
  Future<(int, Object?)> run(
    List<Map<String, Object?>> entries, {
    required bool insertOnly,
    void Function(int sent)? onSent,
  }) async {
    var sent = 0;
    for (var i = 0; i < entries.length; i += LibraryWriteApi.maxEntries) {
      final chunk = entries.skip(i).take(LibraryWriteApi.maxEntries).toList();
      try {
        await _chunk(chunk, insertOnly);
      } catch (e, st) {
        _logger.severe('An import stopped after $sent entries', e, st);
        return (sent, e);
      }
      sent += chunk.length;
      onSent?.call(sent);
    }
    return (sent, null);
  }

  /// A batch with one bad entry is refused as a whole, so halving it finds the entry.
  Future<void> _chunk(List<Map<String, Object?>> chunk, bool insertOnly) async {
    try {
      await _retrying(chunk, insertOnly);
    } on ApiException catch (e) {
      if (!const {400, 404, 413, 422}.contains(e.statusCode)) rethrow;
      if (chunk.length == 1) {
        _logger.warning(
          'The server refused an imported entry: ${e.statusCode}',
        );
        return;
      }
      final half = chunk.length ~/ 2;
      await _chunk(chunk.sublist(0, half), insertOnly);
      await _chunk(chunk.sublist(half), insertOnly);
    }
  }

  /// Sending again is safe: the same values are written, and an insert skips what is there.
  Future<void> _retrying(
    List<Map<String, Object?>> chunk,
    bool insertOnly,
  ) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _send(chunk, insertOnly: insertOnly);
      } catch (e) {
        final passing =
            e is NetworkException ||
            (e is ApiException && (e.statusCode == 409 || e.statusCode >= 500));
        if (!passing || attempt == _attempts) rethrow;
        await _pause(Duration(seconds: 2 * attempt));
      }
    }
  }
}

extension PlannedRequests on Iterable<PlannedWrite> {
  List<Map<String, Object?>> get requests => [
    for (final w in this) w.toRequest(),
  ];
}
