import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

mixin SeriesFetchMixin {
  final logger = LoggingService.logger;

  final Map<String, Series> _cache = {};
  final Map<String, DateTime> _cachedAt = {};
  final Map<String, Future<Series>> _inFlight = {};

  static const int _maxCacheSize = 200;

  static const Duration cacheTtl = Duration(minutes: 15);

  static const int _maxMergeHops = 3;

  ApiClient get seriesApi => _defaultApi;
  static final ApiClient _defaultApi = ApiClient(healthContext: 'series');

  DateTime now() => DateTime.now();

  Map<String, Series> get cache => _cache;

  void precacheSeries(Series series) => _store(series.id, series);

  Future<Series> fetchSeries(String id) async {
    final cached = _freshCached(id);
    if (cached != null) {
      // Preferences may have changed since this was cached.
      _assertAllowedByContentRating(cached, evictOnBlock: id);
      logger.fine('Returning cached series data for ID: $id');
      return cached;
    }
    return _load(id);
  }

  Future<Series> refreshSeries(String id) => _load(id);

  /// Up to 50 ids, keyed by the id asked for. Null: no such series, or its rating is filtered.
  /// An id left out of the map could not be fetched this time and is worth asking for again.
  Future<Map<String, Series?>> fetchSeriesBatch(List<String> ids) async {
    final prefs = SettingsManager().contentPreferences;
    final result = <String, Series?>{};
    for (final s in await _fetchBatchChunk(ids)) {
      final allowed =
          prefs.isEmpty || prefs.contains(s.contentRating.toLowerCase());
      result[s.id] = allowed ? s : null;
    }
    // The batch silently omits merged and deleted ids; only a single get follows a merge.
    for (final id in ids) {
      if (result.containsKey(id)) continue;
      try {
        result[id] = await fetchSeries(id);
      } on ApiException catch (e) {
        if (!_isRejection(e.statusCode)) break;
        result[id] = null;
      } on AppException {
        break;
      }
    }
    return result;
  }

  Future<List<Series>> _fetchBatchChunk(List<String> ids) async {
    try {
      return await seriesApi.getJson(
        ApiClient.uri('${AppConstants.baseApiUrl}/series/batch', {'id': ids}),
        operation: 'fetch series batch',
        parse: (json) => parseDataList(json, Series.fromJson),
      );
    } on ApiException catch (e) {
      if (!_isRejection(e.statusCode)) rethrow;
      if (ids.length == 1) return const [];
      // One id the API refuses fails the whole request; halving isolates it.
      final mid = ids.length ~/ 2;
      return [
        ...await _fetchBatchChunk(ids.sublist(0, mid)),
        ...await _fetchBatchChunk(ids.sublist(mid)),
      ];
    }
  }

  static bool _isRejection(int status) =>
      status >= 400 && status < 500 && status != 429;

  // Failures are expected here (filtered, merged away, offline): only logged, never unhandled.
  void prefetchSeries(String id) {
    if (_freshCached(id) != null) return;
    _load(id).then<void>(
      (_) {},
      onError: (Object e) => logger.fine('Prefetch of series $id failed: $e'),
    );
  }

  Series? _freshCached(String id) {
    final cached = _cache[id];
    final at = _cachedAt[id];
    if (cached == null || at == null) return null;
    return now().difference(at) < cacheTtl ? cached : null;
  }

  Future<Series> _load(String id) =>
      // Block body: returning the removed future would make whenComplete await itself.
      _inFlight[id] ??= _request(id).whenComplete(() {
        _inFlight.remove(id);
      });

  Future<Series> _request(String id, {int hops = 0}) async {
    final response = await seriesApi.send(
      ApiClient.uri('${AppConstants.baseApiUrl}/series/$id'),
      operation: 'fetch series',
      acceptedStatuses: const {200, 404},
    );

    if (response.statusCode == 404) {
      logger.warning('Series not found: $id');
      throw ApiException(
        message: 'Series not found',
        statusCode: 404,
        responseBody: response.body,
        code: 'NOT_FOUND',
      );
    }

    final series = ApiClient.decode(
      response.body,
      operation: 'fetch series',
      parse: (json) {
        final data = dataObject(json);
        if (data == null) {
          throw const FormatException('series response has no data object');
        }
        return Series.fromJson(data);
      },
    );

    final target = series.mergedWith;
    if (series.state == 'merged' &&
        target != null &&
        target.isNotEmpty &&
        target != id &&
        hops < _maxMergeHops) {
      logger.info('Series $id was merged into $target; following');
      final merged = await _request(target, hops: hops + 1);
      _store(id, merged);
      return merged;
    }

    _assertAllowedByContentRating(series);

    logger.info('Successfully fetched series: ${series.title} ($id)');
    _store(id, series);
    return series;
  }

  void _store(String id, Series series) {
    // Remove first: re-inserting refreshes recency, and replacing an id must not evict another.
    _cache.remove(id);
    while (_cache.length >= _maxCacheSize) {
      _cachedAt.remove(_cache.keys.first);
      _cache.remove(_cache.keys.first);
    }
    _cache[id] = series;
    _cachedAt[id] = now();
  }

  /// A 403, so the UI treats it as "you may not view this" rather than a retryable transport error.
  void _assertAllowedByContentRating(Series series, {String? evictOnBlock}) {
    final prefs = SettingsManager().contentPreferences;
    if (prefs.isEmpty) return;
    if (prefs.contains(series.contentRating.toLowerCase())) return;

    if (evictOnBlock != null) {
      _cache.remove(evictOnBlock);
      _cachedAt.remove(evictOnBlock);
    }
    logger.warning(
      'Series ${series.title} (${series.id}) blocked due to content rating: '
      '${series.contentRating}',
    );
    throw ApiException(
      message: 'This content is filtered by your content rating settings.',
      statusCode: 403,
      code: 'CONTENT_FILTERED',
    );
  }
}
