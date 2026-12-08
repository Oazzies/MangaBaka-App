import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// `/v2/my/library/bulk`. Only a 429 is sent again, as the server refused it unread.
class LibraryBulkApi {
  static final _logger = LoggingService.logger;
  static const String _base = '${AppConstants.baseApiUrlV2}/my/library/bulk';
  static const int maxIds = 100;
  static const int maxFiltered = 2500;
  static const String libraryChanged = 'library_changed';

  // A filter target can touch 2500 series in one call; the usual timeout would leave its outcome unknown.
  static const Duration _writeTimeout = Duration(seconds: 120);

  final ProfileAuthService Function() _auth;
  final AuthorizedApi _api;

  LibraryBulkApi({
    required ProfileAuthService Function() auth,
    http.Client? client,
  }) : _auth = auth,
       _api = AuthorizedApi(auth: auth, client: client);

  Future<LibraryBulkSummary> summary(LibraryBulkFilter filter) async {
    final uri = ApiClient.uri('$_base/summary', filter.toJson());
    final body = await _send(
      'count bulk target',
      (c, h) => c.get(uri, headers: h),
      json: false,
    );
    return ApiClient.decode(
      body,
      operation: 'count bulk target',
      parse: (json) {
        final data = dataObject(json);
        final matched = data?['matched'];
        final lists = data?['lists'];
        if (matched is! num || lists is! List) {
          throw const FormatException('summary had no matched count or lists');
        }
        final counts = <int, int>{};
        for (final l in lists) {
          if (l case {'id': final num id, 'series_count': final num n}) {
            counts[id.toInt()] = n.toInt();
          } else {
            throw const FormatException('summary list without a count');
          }
        }
        return LibraryBulkSummary(matched: matched.toInt(), lists: counts);
      },
    );
  }

  Future<void> sendIds(List<int> seriesIds, LibraryBulkChange change) {
    if (seriesIds.isEmpty || seriesIds.length > maxIds) {
      throw ArgumentError.value(seriesIds.length, 'seriesIds', '1 to $maxIds');
    }
    return _post({'series_ids': seriesIds}, change);
  }

  Future<void> sendFilter(
    LibraryBulkFilter filter,
    int expectedCount,
    FilterableBulkChange change,
  ) {
    if (expectedCount < 0 || expectedCount > maxFiltered) {
      throw ArgumentError.value(expectedCount, 'expectedCount');
    }
    return _post({
      'filter': filter.toJson(),
      'expected_count': expectedCount,
    }, change);
  }

  Future<void> _post(Map<String, Object> target, LibraryBulkChange change) =>
      _send(
        'bulk ${change.toJson()['action']}',
        (c, h) => c.post(
          Uri.parse(_base),
          headers: h,
          body: jsonEncode({'target': target, 'change': change.toJson()}),
        ),
        timeout: _writeTimeout,
      );

  Future<String> _send(
    String operation,
    AuthorizedRequest request, {
    bool json = true,
    Duration timeout = const Duration(
      seconds: AppConstants.networkTimeoutSeconds,
    ),
  }) async {
    if (!_auth().isLoggedIn) throw SessionExpiredException();
    _logger.info('Library: $operation');
    final response = await _api.send(
      operation,
      request,
      json: json,
      timeout: timeout,
    );
    final status = response.statusCode;
    if (status == 200) return response.body;
    _logger.severe('Library: $operation failed. Status: $status');
    throw ApiException(
      message: 'Failed to $operation',
      statusCode: status,
      responseBody: response.body,
      code: _codeOf(response.body) ?? 'REQUEST_FAILED',
    );
  }

  static String? _codeOf(String body) {
    try {
      final json = jsonDecode(body);
      return json is Map && json['code'] is String ? json['code'] : null;
    } on FormatException {
      return null;
    }
  }
}
