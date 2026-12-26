part of 'home_service.dart';

Future<List<Series>?> _fetchForYou(
  HomeService service, {
  required int limit,
  required bool throwOnError,
}) async {
  try {
    final page = await _recommendations(service, {
      'limit': limit,
      ...service._contentParams(),
    });
    if (page == null) return null;
    final series = await service._titles.canonicalize(page.items);
    HomeService._logger.info('For-you returned ${series.length} series');
    return _notDismissed(series);
  } catch (e) {
    HomeService._logger.warning('HomeService failed to fetch for-you: $e');
    if (throwOnError) rethrow;
    return null;
  }
}

/// Recommendations carry little but a cover and a score, so a list looks its series up.
Future<SeriesSearchResult> _searchForYou(
  HomeService service,
  Map<String, dynamic> params,
) async {
  final allowed = SettingsManager().contentPreferences.toSet();
  // A picked content rating may narrow the user's preference, never widen it.
  final picked = params['content_rating'];
  final both = picked is List && allowed.isNotEmpty
      ? picked.where(allowed.contains).toList()
      : picked;
  final page = await _recommendations(service, {
    ...params,
    ...service._contentParams(),
    if (both is List && both.isNotEmpty) 'content_rating': both,
  });
  if (page == null) return SeriesSearchResult(series: const [], total: 0);
  final kept = _notDismissed(page.items);
  final known = kept.isEmpty
      ? const <Series>[]
      : await service._api
            .withContext('home:for-you-series')
            .getJson(
              ApiClient.uri('${HomeService._v2Base}/series/batch', {
                'id': [for (final s in kept) s.id],
              }),
              operation: 'fetch recommended series',
              parse: (json) => parseDataList(json, Series.fromSimilarJson),
            );
  final byId = {for (final s in known) s.id: s};
  return SeriesSearchResult(
    series: await service._titles.canonicalize([
      for (final s in kept) ?byId[s.id],
    ]),
    total: page.total ?? 0,
    receivedCount: page.items.length,
  );
}

List<Series> _notDismissed(List<Series> series) {
  final dismissed = SettingsManager().dismissedRecommendations.toSet();
  if (dismissed.isEmpty) return series;
  return [
    for (final s in series)
      if (!dismissed.contains(s.id)) s,
  ];
}

/// Null without a usable session. The endpoint answers with `results`, not `data`.
Future<PagedList<Series>?> _recommendations(
  HomeService service,
  Map<String, dynamic> params,
) async {
  final headers = await service._authHeaders();
  if (headers == null) return null;
  return service._api
      .withContext('home:for-you')
      .getJson(
        ApiClient.uri(
          '${AppConstants.baseApiUrl}/my/series/recommendations',
          params,
        ),
        operation: 'fetch for-you',
        parse: (json) {
          final list = json is Map ? json['results'] ?? json['data'] : null;
          final parsed = <Series>[];
          for (final m
              in list is List ? list.whereType<Map>() : const <Map>[]) {
            // One malformed recommendation must not empty the whole rail.
            try {
              parsed.add(
                Series.fromRecommendationJson(m.cast<String, dynamic>()),
              );
            } catch (e) {
              HomeService._logger.fine('Skipping malformed recommendation: $e');
            }
          }
          return PagedList(
            parsed,
            hasNext: hasNextPage(json),
            total: totalCount(json),
          );
        },
        headers: headers,
      );
}

Future<List<Series>> _fetchPublisherCovers(
  HomeService service,
  String publisherId,
) => service._api
    .withContext('home:publisher-covers')
    .getJson(
      service._v2Uri('/series/search', {
        'publisher_id': publisherId,
        'sort_by': 'popularity_asc',
        'limit': PublisherCovers.perPublisher,
      }),
      operation: 'fetch publisher covers',
      parse: (json) => parseDataList(json, Series.fromSimilarJson),
    );
