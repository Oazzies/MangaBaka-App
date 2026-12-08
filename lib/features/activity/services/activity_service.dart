import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// `/v2/my/activity` needs `library.read`, which every session has had since sign-in shipped.
class ActivityService {
  static const String _base = AppConstants.baseApiUrlV2;
  static const int pageMax = 30;
  static final _logger = LoggingService.logger;

  final ApiClient _api;
  final http.Client? _http;
  final ProfileAuthService? _authOverride;
  late final AuthorizedApi _authed = AuthorizedApi(
    auth: () => _auth,
    client: _http,
  );

  ActivityService({
    http.Client? client,
    ApiClient? api,
    ProfileAuthService? auth,
  }) : _http = client,
       _authOverride = auth,
       _api = api ?? ApiClient(healthContext: 'activity', client: client);

  ProfileAuthService get _auth => _authOverride ?? getIt<ProfileAuthService>();

  Future<ActivityPage> mine({
    ActivityQuery query = const ActivityQuery(),
    String? cursor,
    int limit = pageMax,
  }) async {
    const operation = 'fetch my activity';
    if (!_auth.isLoggedIn) throw SessionExpiredException();
    final uri = _uri('$_base/my/activity', query, cursor, limit);
    _logger.info('Activity: $operation');
    final response = await _authed.send(
      operation,
      (c, h) => c.get(uri, headers: h),
      json: false,
    );
    if (response.statusCode != 200) {
      _logger.severe('$operation failed. Status: ${response.statusCode}');
      throw ApiException(
        message: 'Failed to $operation',
        statusCode: response.statusCode,
        code: 'REQUEST_FAILED',
      );
    }
    return ApiClient.decode(
      response.body,
      operation: operation,
      parse: ActivityPage.fromJson,
    );
  }

  Future<ActivityPage> forUser(
    String username, {
    ActivityQuery query = const ActivityQuery(),
    String? cursor,
    int limit = pageMax,
  }) => _api.getJson(
    _uri(
      '$_base/users/${Uri.encodeComponent(username)}/activity',
      query,
      cursor,
      limit,
    ),
    operation: 'fetch user activity',
    parse: ActivityPage.fromJson,
  );

  static Uri _uri(String url, ActivityQuery query, String? cursor, int limit) =>
      ApiClient.uri(url, {
        ...query.toParams(),
        'limit': limit.clamp(1, pageMax),
        'cursor': cursor,
      });

  void dispose() => _api.close();
}
