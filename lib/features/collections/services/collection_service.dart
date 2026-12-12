import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

export 'package:mangabaka_app/core/network/paged_list.dart';

class CollectionService {
  static const String _base = AppConstants.baseApiUrl;

  final ApiClient _api;

  CollectionService({http.Client? client, ApiClient? api})
    : _api = api ?? ApiClient(healthContext: 'collections', client: client);

  /// There are a few dozen editions, so every page is read up front.
  Future<List<Edition>> fetchEditions() async {
    final all = <Edition>[];
    for (var page = 1; page <= 5; page++) {
      final result = await _api.getJson(
        ApiClient.uri('$_base/editions/all', {'page': page, 'limit': 50}),
        operation: 'fetch editions',
        parse: (json) => PagedList(
          parseDataList(json, Edition.fromJson),
          hasNext: hasNextPage(json),
        ),
      );
      all.addAll(result.items);
      if (!result.hasNext) break;
    }
    return all;
  }

  Future<PagedList<SeriesCollection>> fetchPublisherCollections(
    String publisherId, {
    int page = 1,
    int limit = 25,
  }) {
    return _api.getJson(
      ApiClient.uri('$_base/publishers/$publisherId/collections', {
        'page': page,
        'limit': limit,
      }),
      operation: 'fetch publisher collections',
      parse: (json) => PagedList(
        parseDataList(json, SeriesCollection.fromJson),
        hasNext: hasNextPage(json),
      ),
    );
  }

  Future<PagedList<SeriesWork>> fetchCollectionWorks(
    String collectionId, {
    int page = 1,
    int limit = 30,
  }) {
    return _api.getJson(
      ApiClient.uri('$_base/collections/$collectionId/works', {
        'page': page,
        'limit': limit,
      }),
      operation: 'fetch collection works',
      parse: (json) => PagedList(
        parseDataList(json, SeriesWork.fromJson),
        hasNext: hasNextPage(json),
      ),
    );
  }

  Future<WorkDetail> fetchWork(String id) async {
    final work = await _api.getJson(
      ApiClient.uri('$_base/works/$id/full'),
      operation: 'fetch work',
      parse: (json) => WorkDetail.fromJson(_object(json, 'work')),
    );
    final allowed = SettingsManager().contentPreferences;
    final rating = work.seriesContentRating.toLowerCase();
    // Same refusal as a filtered series, so a work link cannot reach around the filter.
    if (allowed.isNotEmpty && rating.isNotEmpty && !allowed.contains(rating)) {
      throw ApiException(
        message: 'This content is filtered by your content rating settings.',
        statusCode: 403,
        code: 'CONTENT_FILTERED',
      );
    }
    return work;
  }

  Future<Edition> fetchEdition(String id) {
    return _api.getJson(
      ApiClient.uri('$_base/editions/$id'),
      operation: 'fetch edition',
      parse: (json) => Edition.fromJson(_object(json, 'edition')),
    );
  }

  static Map<String, dynamic> _object(dynamic json, String what) =>
      dataObject(json) ??
      (throw FormatException('$what response has no data object'));

  void dispose() => _api.close();
}
