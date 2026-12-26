part of 'home_service.dart';

Future<List<TopGenre>?> _fetchTopGenres(HomeService service, int limit) async {
  final headers = await service._authHeaders();
  if (headers == null) return null;
  try {
    final genres = await service._api
        .withContext('home:top-genres')
        .getJson(
          ApiClient.uri(
            '${AppConstants.baseApiUrl}/my/series/discover/top-genres',
            {'limit': limit},
          ),
          operation: 'fetch top genres',
          parse: (json) {
            final results = json is Map ? json['results'] : null;
            if (results is! List) return const <TopGenre>[];
            return results
                .map(TopGenre.tryParse)
                .whereType<TopGenre>()
                .toList(growable: false);
          },
          headers: headers,
        );
    HomeService._logger.info(
      'HomeService top genres: ${genres.map((g) => g.name)}',
    );
    return genres;
  } catch (e) {
    HomeService._logger.warning('HomeService failed to fetch top genres: $e');
    return null;
  }
}

Future<ForYouReadiness?> _fetchForYouReadiness(
  HomeService service, {
  required bool throwOnError,
}) async {
  final headers = await service._authHeaders();
  if (headers == null) return null;

  try {
    final readiness = await service._api.getJson(
      ApiClient.uri(
        '${AppConstants.baseApiUrl}/my/series/recommendations/status',
      ),
      operation: 'probe For-You readiness',
      parse: (json) =>
          ForYouReadiness.fromJson((json as Map).cast<String, dynamic>()),
      headers: headers,
    );
    HomeService._logger.info(
      'For-You readiness: coldStart=${readiness.coldStart} '
      'stale=${readiness.profileStale} library=${readiness.libraryCount}',
    );
    return readiness;
  } catch (e) {
    HomeService._logger.warning('For-You readiness probe failed: $e');
    if (throwOnError) rethrow;
    return null;
  }
}

Future<PagedList<SeriesWork>> _fetchUpcomingPage(
  HomeService service, {
  required int page,
  required int limit,
  required int days,
}) async {
  final works = await service._api
      .withContext('home:upcoming')
      .getJson(
        ApiClient.uri('${AppConstants.baseApiUrl}/works/upcoming', {
          'page': page,
          'limit': limit,
          'days': days,
        }),
        operation: 'fetch upcoming works',
        parse: (json) => PagedList(
          parseDataList(json, SeriesWork.fromJson),
          hasNext: hasNextPage(json),
          total: totalCount(json),
        ),
      );
  HomeService._logger.info(
    'HomeService upcoming returned ${works.items.length} works',
  );
  return works;
}

/// v2 answers the same batch in a quarter of the bytes v1 needs.
Future<List<UpcomingSeries>> _fetchUpcomingSeries(
  HomeService service,
  List<String> ids,
) => service._api
    .withContext('home:upcoming-series')
    .getJson(
      ApiClient.uri('${HomeService._v2Base}/series/batch', {'id': ids}),
      operation: 'fetch upcoming series',
      parse: (json) => parseDataList(json, UpcomingSeries.fromJson),
    );
