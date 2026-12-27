import 'dart:convert';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';

/// `POST /v1/my/library/batch`: all entries of a call are written, or none.
class LibraryWriteApi {
  LibraryWriteApi(this._api);

  static const int maxEntries = 100;

  // The outcome of a write that timed out is unknown, so give a full batch the time it needs.
  static const Duration _timeout = Duration(seconds: 60);

  final AuthorizedApi _api;

  /// With [insertOnly] a series already in the library is skipped instead of changed.
  Future<void> send(
    List<Map<String, Object?>> entries, {
    required bool insertOnly,
  }) async {
    if (entries.isEmpty || entries.length > maxEntries) {
      throw ArgumentError.value(entries.length, 'entries', '1 to $maxEntries');
    }
    final uri = Uri.parse(
      '${LibraryConstants.baseUrl}/batch',
    ).replace(queryParameters: {if (insertOnly) 'insert_only': 'true'});
    final response = await _api.send(
      'Import entries',
      (client, headers) =>
          client.post(uri, headers: headers, body: jsonEncode(entries)),
      timeout: _timeout,
    );
    if (response.statusCode != 200) {
      throw ApiException(
        message: 'Failed to import entries',
        statusCode: response.statusCode,
        responseBody: response.body,
        code: 'IMPORT_FAILED',
      );
    }
  }
}
