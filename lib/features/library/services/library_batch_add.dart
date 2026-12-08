import 'dart:convert';
import 'dart:math';

import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/library/models/library_batch_add_result.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';

/// `insert_only` makes the server skip a series already on the account instead of patching its
/// state, so an import can never overwrite an entry the local copy did not know about.
Future<LibraryBatchAddResult> addLibraryEntriesInBatches({
  required AuthorizedApi api,
  required Logger logger,
  required List<String> seriesIds,
  required String state,
  required int chunkSize,
}) async {
  final ids = <int>{for (final id in seriesIds) ?int.tryParse(id)}.toList();
  if (ids.isEmpty) return const LibraryBatchAddResult();

  logger.info('Batch-adding ${ids.length} series with state: $state');
  final uri = Uri.parse(
    '${LibraryConstants.baseUrl}/batch',
  ).replace(queryParameters: const {'insert_only': 'true'});
  final added = <String>{};
  final skipped = <String>{};
  final failed = <String>{};

  for (var i = 0; i < ids.length; i += chunkSize) {
    final chunk = ids.sublist(i, min(i + chunkSize, ids.length));
    if (failed.isNotEmpty) {
      failed.addAll(chunk.map((id) => '$id'));
      continue;
    }
    try {
      final response = await api.send(
        'Batch add',
        (client, headers) => client.post(
          uri,
          headers: headers,
          body: jsonEncode([
            for (final id in chunk) {'series_id': id, 'state': state},
          ]),
        ),
      );
      if (response.statusCode != 200) {
        logger.severe('Batch add failed. Status: ${response.statusCode}');
        throw ApiException(
          message: 'Failed to add series to library',
          statusCode: response.statusCode,
          responseBody: response.body,
          code: 'BATCH_CREATE_FAILED',
        );
      }
      final actions = _actions(response.body, logger);
      for (final id in chunk) {
        (actions[id] == 'skipped' ? skipped : added).add('$id');
      }
    } catch (e, st) {
      if (added.isEmpty && skipped.isEmpty) rethrow;
      logger.severe('Batch add stopped after an accepted chunk', e, st);
      failed.addAll(chunk.map((id) => '$id'));
    }
  }
  return LibraryBatchAddResult(added: added, skipped: skipped, failed: failed);
}

/// The chunk is already accepted; a bad body only costs telling added from skipped.
Map<int, String> _actions(String body, Logger logger) {
  try {
    final decoded = jsonDecode(body);
    final data = decoded is Map ? decoded['data'] : null;
    if (data is! List) return const {};
    return {
      for (final item in data)
        if (item is Map && item['series_id'] is int)
          item['series_id'] as int: '${item['action']}',
    };
  } on FormatException catch (e) {
    logger.warning('Batch add response was not JSON: $e');
    return const {};
  }
}
