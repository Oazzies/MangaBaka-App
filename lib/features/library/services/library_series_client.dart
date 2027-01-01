import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/network/rate_limited_client.dart';
import 'package:mangabaka_app/features/library/constants/library_constants.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// What a lookup found. [failed] holds ids that could not be fetched this
/// time, though they may exist: a later try may work. Series the catalog
/// doesn't have are in neither list.
class SeriesLookup {
  const SeriesLookup(this.series, {this.failed = const {}});

  final List<Series> series;
  final Set<String> failed;
}

/// Fetches catalog series for library entries, from v1: only v1 has canonical
/// titles plus the genres, tags, year and links the library filters use.
class LibrarySeriesClient {
  LibrarySeriesClient({
    required Logger logger,
    Future<void> Function(Duration)? pause,
  }) : _logger = logger,
       _pause = pause ?? Future<void>.delayed;

  /// The most ids one batch request takes.
  static const int batchSize = 50;

  final Logger _logger;
  final Future<void> Function(Duration) _pause;

  /// Fills in what the batch leaves out: merged and deleted series, whose
  /// library entries stay in the change feed until it deletes them. A single
  /// lookup that fails is reported in [SeriesLookup.failed], so one bad series
  /// can't fail every sync; a batch that can't be reached still throws. Once
  /// [isStale] is true no further request is sent, and what was found returns.
  Future<SeriesLookup> fetch(
    List<String> ids, {
    bool Function()? isStale,
  }) async {
    // One client for the whole lookup keeps its connections alive between requests.
    final client = RateLimitedClient(http.Client());
    try {
      return await _fetchWith(client, ids, isStale);
    } finally {
      client.close();
    }
  }

  Future<SeriesLookup> _fetchWith(
    http.Client client,
    List<String> ids,
    bool Function()? isStale,
  ) async {
    final found = <Series>[];
    final failed = <String>{};
    var requests = 0;
    bool stopped() => requests++ > 0 && (isStale?.call() ?? false);

    for (var i = 0; i < ids.length; i += batchSize) {
      if (stopped()) return SeriesLookup(found);
      final end = i + batchSize > ids.length ? ids.length : i + batchSize;
      found.addAll(await _fetchChunk(client, ids.sublist(i, end), failed));
    }
    final have = {for (final s in found) s.id};
    for (final id in ids) {
      if (have.contains(id) || failed.contains(id)) continue;
      if (stopped()) return SeriesLookup(found, failed: failed);
      try {
        final one = await _fetchOne(client, id);
        if (one != null) found.add(one);
      } on AppException catch (e) {
        _logger.warning('Series $id could not be fetched: $e');
        failed.add(id);
      }
    }
    return SeriesLookup(found, failed: failed);
  }

  /// A body that can't be read adds the chunk to [failed]; it is not split.
  Future<List<Series>> _fetchChunk(
    http.Client client,
    List<String> chunk,
    Set<String> failed,
  ) async {
    final uri = Uri.parse(
      '${AppConstants.baseApiUrl}/series/batch',
    ).replace(queryParameters: {'id': chunk});
    final response = await _get(client, uri, 'Series batch');
    if (response.statusCode != 200) {
      _logger.warning(
        'Series batch got ${response.statusCode} for ${chunk.length} ids: '
        '${response.body}',
      );
      if (chunk.length == 1) return const [];
      final mid = chunk.length ~/ 2;
      return [
        ...await _fetchChunk(client, chunk.sublist(0, mid), failed),
        ...await _fetchChunk(client, chunk.sublist(mid), failed),
      ];
    }

    final Object? data;
    try {
      data = await _data(response, 'Series batch');
    } on ParseException catch (e) {
      _logger.warning('$e');
      failed.addAll(chunk);
      return const [];
    }
    final found = <Series>[];
    if (data is List) {
      for (final item in data) {
        try {
          found.add(Series.fromJson((item as Map).cast<String, dynamic>()));
        } catch (e, st) {
          _logger.warning('Skipping malformed series in batch', e, st);
        }
      }
    }
    return found;
  }

  /// Null when the catalog has no series with [id] at all: a 404. Any other
  /// answer that isn't a series throws, so the caller can try again later.
  Future<Series?> _fetchOne(http.Client client, String id) async {
    final uri = Uri.parse('${AppConstants.baseApiUrl}/series/$id');
    final response = await _get(client, uri, 'Series $id');
    final status = response.statusCode;
    if (status == 404) {
      _logger.warning('Series $id is not in the catalog; skipped.');
      return null;
    }
    if (status != 200) {
      throw ApiException(message: 'Series $id got $status', statusCode: status);
    }
    final data = await _data(response, 'Series $id');
    if (data is! Map) {
      throw ParseException(message: 'Series $id: the body holds no series');
    }
    try {
      return Series.fromJson(data.cast<String, dynamic>());
    } catch (e, st) {
      _logger.warning('Skipping malformed series $id', e, st);
      return null;
    }
  }

  /// The `data` of a 200 body. A proxy or CDN error page can come back as a 200.
  Future<Object?> _data(http.Response response, String label) async {
    final body = (response.bodyBytes, response.headers['content-type']);
    try {
      return body.$1.length > _offThread
          ? await compute(_decode, body)
          : _decode(body);
    } on FormatException catch (e, st) {
      throw _unreadable(label, e, st);
    } on TypeError catch (e, st) {
      throw _unreadable(label, e, st);
    }
  }

  // A full batch is close to 3 MB, and reading it takes longer than a few frames.
  static const int _offThread = 256 * 1024;

  static Object? _decode((Uint8List bytes, String? contentType) body) {
    final (bytes, contentType) = body;
    final response = http.Response.bytes(
      bytes,
      200,
      headers: {'content-type': ?contentType},
    );
    final data = (jsonDecode(response.body) as Map)['data'];
    if (data is List) {
      for (final series in data.whereType<Map>()) {
        _unused.forEach(series.remove);
      }
    }
    return data;
  }

  // Most of a batch, and [Series.fromJson] reads neither.
  static const _unused = ['tags_v2', 'relationships_v2'];

  ParseException _unreadable(String label, Object e, StackTrace st) =>
      ParseException(
        message: '$label: the body is not API JSON',
        originalError: e,
        stackTrace: st,
      );

  /// Retries 429 and 5xx; any other status is returned for the caller to handle.
  Future<http.Response> _get(
    http.Client client,
    Uri uri,
    String label, {
    int attempt = 0,
  }) async {
    try {
      final response = await client
          .get(uri, headers: {'User-Agent': LibraryConstants.userAgent})
          .timeout(Duration(seconds: AppConstants.networkTimeoutSeconds));
      final status = response.statusCode;
      if (status != 429 && status < 500) return response;
      if (attempt >= 5) {
        throw ApiException(
          message: '$label failed: $status',
          statusCode: status,
        );
      }
      final wait =
          int.tryParse(response.headers['retry-after'] ?? '') ?? (2 << attempt);
      _logger.warning(
        '$label got $status; retrying in ${wait}s (attempt ${attempt + 1}).',
      );
      await _pause(Duration(seconds: wait.clamp(1, 60)));
      return await _get(client, uri, label, attempt: attempt + 1);
    } on TimeoutException catch (e, st) {
      throw NetworkException(
        message: 'Request timed out.',
        code: 'TIMEOUT',
        originalError: e,
        stackTrace: st,
      );
    } on http.ClientException catch (e, st) {
      throw _networkError(e, st);
    } on SocketException catch (e, st) {
      throw _networkError(e, st);
    }
  }

  NetworkException _networkError(Object e, StackTrace st) => NetworkException(
    message: 'Network error.',
    code: 'NETWORK_ERROR',
    originalError: e,
    stackTrace: st,
  );
}
