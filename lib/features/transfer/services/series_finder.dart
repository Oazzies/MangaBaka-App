import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// Finds one series in the catalog. Nothing is filtered by content preference: dropping a series
/// someone named looks like a bug.
class SeriesFinder {
  SeriesFinder({ApiClient? api})
    : _api = api ?? ApiClient(healthContext: 'import-lookup');

  static const int _candidates = 8;

  final ApiClient _api;

  Future<List<Series>> bySource(TrackerSite site, String id) async {
    final response = await _api.send(
      ApiClient.uri(
        '${AppConstants.baseApiUrl}/source/${site.path}/'
        '${Uri.encodeComponent(id)}',
      ),
      operation: 'look up tracker id',
      // An id no tracker could have is answered with a 400.
      acceptedStatuses: const {200, 400, 404},
    );
    if (response.statusCode != 200) return const [];
    return ApiClient.decode(
      response.body,
      operation: 'look up tracker id',
      parse: (json) => [
        if (dataObject(json)?['series'] case final List<dynamic> found)
          for (final item in found)
            if (item is Map) Series.fromJson(item.cast<String, dynamic>()),
      ].where(_isActive).toList(),
    );
  }

  Future<List<Series>> byTitle(String title) => _api.getJson(
    ApiClient.uri('${AppConstants.baseApiUrlV2}/series/match', {
      'q': title,
      'limit': _candidates,
    }),
    operation: 'match series',
    parse: (json) =>
        parseDataList(json, Series.fromSimilarJson).where(_isActive).toList(),
  );

  static bool _isActive(Series s) => s.state.isEmpty || s.state == 'active';

  void dispose() => _api.close();
}
