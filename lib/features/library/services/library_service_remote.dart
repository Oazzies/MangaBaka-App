part of 'library_service.dart';

Future<void> _saveEntriesImpl(
  LibraryService self,
  List<api.LibraryEntry> entries,
) async {
  if (entries.isEmpty) return;
  await self._db.transaction(() async {
    await self._db.seriesDao.upsertSeries(
      entries.map((e) => e.series).toList(),
    );
    await self._db.libraryEntriesDao.upsertLibraryEntries(entries);
  });
}

DateTime? _parseAsUtcImpl(String dateStr) {
  if (dateStr.isEmpty) return null;
  final numValue = int.tryParse(dateStr);
  if (numValue != null) {
    if (dateStr.length == 10) {
      return DateTime.fromMillisecondsSinceEpoch(numValue * 1000, isUtc: true);
    }
    if (dateStr.length == 13) {
      return DateTime.fromMillisecondsSinceEpoch(numValue, isUtc: true);
    }
  }
  return DateTime.tryParse(dateStr)?.toUtc();
}

Future<LibraryChangesPage> _fetchChangesImpl(
  LibraryService service,
  String? cursor, {
  int retryCount = 0,
}) async {
  final uri = Uri.parse('${AppConstants.baseApiUrlV2}/my/library/changes')
      .replace(
        queryParameters: {
          'limit': '${LibraryService._changesLimit}',
          'cursor': ?cursor,
        },
      );
  service._logger.info('Fetching library changes. URL: $uri');

  try {
    final response = await service._auth.sendAuthorized(
      (token) => http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'User-Agent': LibraryConstants.userAgent,
            },
          )
          .timeout(Duration(seconds: AppConstants.networkTimeoutSeconds)),
    );

    if (response.statusCode == 429) {
      if (retryCount >= LibraryService._maxRateLimitRetries) {
        throw ApiException(
          message: 'Rate limited by server',
          statusCode: response.statusCode,
          code: 'RATE_LIMITED',
        );
      }
      final wait =
          int.tryParse(response.headers['retry-after'] ?? '') ??
          AppConstants.rateLimitRetryDelaySeconds;
      await Future.delayed(Duration(seconds: wait.clamp(1, 60)));
      return _fetchChangesImpl(service, cursor, retryCount: retryCount + 1);
    }
    if (response.statusCode == 400) {
      return const LibraryChangesPage(rejected: true);
    }
    if (response.statusCode != 200) {
      throw ApiException(
        message: 'Fetch failed',
        statusCode: response.statusCode,
      );
    }

    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    final pagination = body is Map ? body['pagination'] : null;
    if (data is! List) {
      throw ParseException(message: 'Library changes had no data list');
    }
    return LibraryChangesPage(
      items: [
        for (final item in data)
          if (item is Map) item.cast<String, dynamic>(),
      ],
      cursor: pagination is Map ? pagination['cursor']?.toString() : null,
      more: pagination is Map && pagination['more'] == true,
    );
  } on AppException {
    rethrow;
  } on TimeoutException catch (e, st) {
    throw NetworkException(
      message: 'Request timed out.',
      code: 'TIMEOUT',
      originalError: e,
      stackTrace: st,
    );
  } on http.ClientException catch (e, st) {
    throw NetworkException(
      message: 'Network error.',
      code: 'NETWORK_ERROR',
      originalError: e,
      stackTrace: st,
    );
  } on SocketException catch (e, st) {
    throw NetworkException(
      message: 'Network error.',
      code: 'NETWORK_ERROR',
      originalError: e,
      stackTrace: st,
    );
  } on FormatException catch (e, st) {
    throw ParseException(
      message: 'Failed to parse library changes',
      originalError: e,
      stackTrace: st,
    );
  }
}

/// Fills in what the batch leaves out: merged and deleted series, whose library entries stay
/// in the change feed until it deletes them.
Future<List<api_series.Series>> _fetchSeriesBatchImpl(
  LibraryService service,
  List<String> ids,
) async {
  final result = <api_series.Series>[];
  for (var i = 0; i < ids.length; i += 50) {
    if (i > 0) {
      // A full scan makes hundreds of these; spacing them keeps under the rate limit.
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    final chunk = ids.sublist(i, i + 50 > ids.length ? ids.length : i + 50);
    result.addAll(await _fetchSeriesChunkImpl(service, chunk));
  }
  final found = {for (final s in result) s.id};
  for (final id in ids.where((id) => !found.contains(id))) {
    final one = await _fetchSeriesOneImpl(service, id);
    if (one != null) result.add(one);
  }
  return result;
}

Future<List<api_series.Series>> _fetchSeriesChunkImpl(
  LibraryService service,
  List<String> chunk,
) async {
  final uri = Uri.parse(
    '${AppConstants.baseApiUrl}/series/batch',
  ).replace(queryParameters: {'id': chunk});
  final response = await _getSeriesImpl(service, uri, 'Series batch');
  if (response.statusCode != 200) {
    service._logger.warning(
      'Series batch got ${response.statusCode} for ${chunk.length} ids: ${response.body}',
    );
    if (chunk.length == 1) return const [];
    final mid = chunk.length ~/ 2;
    return [
      ...await _fetchSeriesChunkImpl(service, chunk.sublist(0, mid)),
      ...await _fetchSeriesChunkImpl(service, chunk.sublist(mid)),
    ];
  }

  final data = (jsonDecode(response.body) as Map)['data'];
  final found = <api_series.Series>[];
  if (data is List) {
    for (final item in data) {
      try {
        found.add(
          api_series.Series.fromJson((item as Map).cast<String, dynamic>()),
        );
      } catch (e, st) {
        service._logger.warning('Skipping malformed series in batch', e, st);
      }
    }
  }
  return found;
}

/// Null when the catalog has no series with [id] at all.
Future<api_series.Series?> _fetchSeriesOneImpl(
  LibraryService service,
  String id,
) async {
  final uri = Uri.parse('${AppConstants.baseApiUrl}/series/$id');
  final response = await _getSeriesImpl(service, uri, 'Series $id');
  final data = response.statusCode == 200
      ? (jsonDecode(response.body) as Map)['data']
      : null;
  if (data is! Map) {
    service._logger.warning('Series $id got ${response.statusCode}; skipped.');
    return null;
  }
  try {
    return api_series.Series.fromJson(data.cast<String, dynamic>());
  } catch (e, st) {
    service._logger.warning('Skipping malformed series $id', e, st);
    return null;
  }
}

/// Retries 429 and 5xx; any other status is returned for the caller to handle.
Future<http.Response> _getSeriesImpl(
  LibraryService service,
  Uri uri,
  String label, {
  int attempt = 0,
}) async {
  try {
    final response = await http
        .get(uri, headers: {'User-Agent': LibraryConstants.userAgent})
        .timeout(Duration(seconds: AppConstants.networkTimeoutSeconds));
    final status = response.statusCode;
    if (status != 429 && status < 500) return response;
    if (attempt >= 5) {
      throw ApiException(message: '$label failed: $status', statusCode: status);
    }
    final wait =
        int.tryParse(response.headers['retry-after'] ?? '') ?? (2 << attempt);
    service._logger.warning(
      '$label got $status; retrying in ${wait}s (attempt ${attempt + 1}).',
    );
    await Future<void>.delayed(Duration(seconds: wait.clamp(1, 60)));
    return _getSeriesImpl(service, uri, label, attempt: attempt + 1);
  } on TimeoutException catch (e, st) {
    throw NetworkException(
      message: 'Request timed out.',
      code: 'TIMEOUT',
      originalError: e,
      stackTrace: st,
    );
  } on http.ClientException catch (e, st) {
    throw NetworkException(
      message: 'Network error.',
      code: 'NETWORK_ERROR',
      originalError: e,
      stackTrace: st,
    );
  } on SocketException catch (e, st) {
    throw NetworkException(
      message: 'Network error.',
      code: 'NETWORK_ERROR',
      originalError: e,
      stackTrace: st,
    );
  }
}

class LibraryChangesPage {
  final List<Map<String, dynamic>> items;

  final String? cursor;
  final bool more;

  final bool rejected;

  const LibraryChangesPage({
    this.items = const [],
    this.cursor,
    this.more = false,
    this.rejected = false,
  });
}

class FetchPageResult {
  final List<api.LibraryEntry> entries;
  final bool isError;

  final int skipped;
  FetchPageResult({
    required this.entries,
    this.isError = false,
    this.skipped = 0,
  });
}

FetchPageResult _parseLibraryPage(String responseBody) {
  final body = jsonDecode(responseBody);
  final data = body is Map ? body['data'] : null;
  if (data is! List) return FetchPageResult(entries: []);
  // A throw would fail the whole sync, identically on every retry, so bad entries are skipped.
  final entries = <api.LibraryEntry>[];
  var skipped = 0;
  for (final item in data) {
    try {
      entries.add(api.LibraryEntry.fromJson(item as Map<String, dynamic>));
    } catch (e, st) {
      LoggingService.logger.warning('Skipping malformed library entry', e, st);
      skipped++;
    }
  }
  return FetchPageResult(entries: entries, skipped: skipped);
}
