import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';

class SourceLookupService {
  static final _logger = LoggingService.logger;
  static const int _maxCached = 100;

  /// `/v1/source/kitsu` takes only numeric ids, while kitsu.app links mostly carry slugs.
  static final Uri _kitsuManga = Uri.parse('https://kitsu.app/api/edge/manga');

  final ApiClient _api;
  final ApiClient _kitsuApi;
  final List<String> Function() _contentPreferences;

  final Map<SourceLink, Future<Series>> _resolved = {};

  SourceLookupService({
    ApiClient? api,
    ApiClient? kitsuApi,
    List<String> Function()? contentPreferences,
  }) : _api = api ?? ApiClient(healthContext: 'source-lookup'),
       _kitsuApi = kitsuApi ?? ApiClient(),
       _contentPreferences =
           contentPreferences ?? (() => SettingsManager().contentPreferences);

  Future<Series> resolve(SourceLink link) async {
    final series = await _remembered(link);
    _assertAllowed(series);
    return series;
  }

  Future<Series> _remembered(SourceLink link) {
    final known = _resolved[link];
    if (known != null) return known;
    if (_resolved.length >= _maxCached) _resolved.remove(_resolved.keys.first);
    final pending = _lookup(link);
    _resolved[link] = pending;
    pending.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_resolved[link], pending)) _resolved.remove(link);
      },
    );
    return pending;
  }

  Future<Series> _lookup(SourceLink link) async {
    if (link.legacyId) {
      throw const SourceLookupException(SourceLookupFailure.legacyLink);
    }
    final id = link.isKitsuSlug ? await _kitsuIdFor(link.id) : link.id;
    _logger.info('Looking up $link');

    final response = await _api.send(
      ApiClient.uri(
        '${AppConstants.baseApiUrl}/source/${link.source.apiPath}/'
        '${Uri.encodeComponent(id)}',
      ),
      operation: 'look up source link',
      acceptedStatuses: const {200, 404},
    );
    if (response.statusCode == 404) _notFound(link);

    final series = ApiClient.decode<Series?>(
      response.body,
      operation: 'look up source link',
      parse: (json) {
        final list = dataObject(json)?['series'];
        final first = list is List ? list.whereType<Map>().firstOrNull : null;
        return first == null
            ? null
            : Series.fromJson(first.cast<String, dynamic>());
      },
    );
    return series ?? _notFound(link);
  }

  Future<String> _kitsuIdFor(String slug) async {
    final id = await _kitsuApi.getJson<String?>(
      ApiClient.uri(_kitsuManga.toString(), {
        'filter[slug]': slug,
        'fields[manga]': 'slug',
      }),
      operation: 'look up kitsu slug',
      headers: const {'Accept': 'application/vnd.api+json'},
      parse: (json) {
        final items = dataList(json);
        return items.isEmpty ? null : items.first['id']?.toString();
      },
    );
    if (id == null || int.tryParse(id) == null) {
      _logger.info('No Kitsu manga for slug $slug');
      throw const SourceLookupException(SourceLookupFailure.notFound);
    }
    return id;
  }

  Never _notFound(SourceLink link) {
    _logger.info('No MangaBaka series for $link');
    throw const SourceLookupException(SourceLookupFailure.notFound);
  }

  /// Checked on every answer, remembered or not: the preferences can change in between.
  void _assertAllowed(Series series) {
    final prefs = _contentPreferences();
    if (prefs.isEmpty || prefs.contains(series.contentRating.toLowerCase())) {
      return;
    }
    _logger.info('Series ${series.id} hidden by content rating');
    throw const SourceLookupException(SourceLookupFailure.filtered);
  }

  void dispose() {
    _api.close();
    _kitsuApi.close();
  }
}
