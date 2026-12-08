import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// Profile v2: your own header (scope `profile`, which every session has), anyone's public
/// profile, and the public badge catalog.
class ProfileApi {
  static const String _base = AppConstants.baseApiUrlV2;
  static final _logger = LoggingService.logger;

  final ApiClient _api;
  final AuthorizedApi _authed;
  Future<List<BadgeDefinition>>? _catalog;

  ProfileApi({
    required ProfileAuthService auth,
    http.Client? client,
    ApiClient? api,
  }) : _api = api ?? ApiClient(healthContext: 'profile', client: client),
       _authed = AuthorizedApi(auth: () => auth, client: client);

  Future<ProfileDetails> fetchMine() => _fetchMy(
    'fetch my profile',
    Uri.parse('$_base/my/profile'),
    ProfileDetails.fromJson,
  );

  /// Your blocks including the ones visitors do not see yet, the saved layout and the catalog.
  Future<MyProfileBlocks> fetchMyBlocks() => _fetchMy(
    'fetch my profile blocks',
    ApiClient.uri('$_base/my/profile/blocks', {
      'content_rating': _contentRatings(),
    }),
    MyProfileBlocks.fromJson,
  );

  Future<T> _fetchMy<T>(
    String operation,
    Uri uri,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _authed.send(
      operation,
      (client, headers) => client.get(uri, headers: headers),
      json: false,
    );
    if (response.statusCode != 200) {
      _logger.severe('$operation failed. Status: ${response.statusCode}');
      throw ServerApiException.fromResponse(
        response.statusCode,
        response.body,
        operation: operation,
      );
    }
    return ApiClient.decode(
      response.body,
      operation: operation,
      parse: (json) => parse(_data(json)),
    );
  }

  /// [PublicProfile.blocks] stay raw for the block renderer.
  Future<PublicProfile> fetchPublic(String username) => _guard(
    () => _api.getJson(
      ApiClient.uri('$_base/users/${Uri.encodeComponent(username)}/profile', {
        'content_rating': _contentRatings(),
      }),
      operation: 'fetch user profile',
      parse: (json) => PublicProfile.fromJson(_data(json)),
    ),
  );

  /// Fetched once per app run; a failure is retried by the next call.
  Future<List<BadgeDefinition>> badgeCatalog() {
    return _catalog ??=
        _guard(
          () => _api.getJson(
            Uri.parse('$_base/badges'),
            operation: 'fetch badge catalog',
            parse: (json) => parseDataList(json, BadgeDefinition.fromJson),
          ),
        ).catchError((Object e) {
          _catalog = null;
          throw e;
        });
  }

  Future<List<ProfileBadge>> resolveBadges(List<EarnedBadge> earned) async {
    if (earned.isEmpty) return const [];
    return ProfileBadge.resolve(earned, await badgeCatalog());
  }

  static List<String> _contentRatings() =>
      SettingsManager().contentPreferences.where((r) => r.isNotEmpty).toList();

  static Map<String, dynamic> _data(dynamic json) =>
      dataObject(json) ??
      (throw const FormatException('response without data'));

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on ServerApiException {
      rethrow;
    } on ApiException catch (e) {
      throw ServerApiException.fromApi(e);
    }
  }
}
