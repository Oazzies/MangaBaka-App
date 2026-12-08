import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// The `/v2/my/library/lists` endpoints. Writes are never retried: a create is not idempotent.
class LibraryListsApi {
  static final _logger = LoggingService.logger;
  static const String _base = '${AppConstants.baseApiUrlV2}/my/library';
  static const int pageLimit = 1000;

  final ProfileAuthService Function() _auth;
  final AuthorizedApi _api;

  LibraryListsApi({
    required http.Client client,
    required ProfileAuthService Function() auth,
  }) : _auth = auth,
       _api = AuthorizedApi(auth: auth, client: client);

  Future<List<LibraryList>> fetchAll() async {
    final out = <LibraryList>[];
    for (var page = 1; ; page++) {
      final uri = ApiClient.uri('$_base/lists', {
        'page': page,
        'limit': pageLimit,
      });
      final body = await _send(
        'fetch lists',
        (c, h) => c.get(uri, headers: h),
      );
      final json = _decode(body, 'fetch lists');
      out.addAll(parseDataList(json, LibraryList.fromJson));
      final more = hasNextPage(json) && dataList(json).isNotEmpty;
      if (!more) return out;
    }
  }

  Future<LibraryList> create(String name, {required bool isPrivate}) async {
    final body = await _send(
      'create list',
      (c, h) => c.post(
        Uri.parse('$_base/lists'),
        headers: h,
        body: jsonEncode({'name': name, 'is_private': isPrivate}),
      ),
    );
    return _list(body, 'create list');
  }

  Future<LibraryList> update(int id, {String? name, bool? isPrivate}) async {
    final body = await _send(
      'update list',
      (c, h) => c.patch(
        Uri.parse('$_base/lists/$id'),
        headers: h,
        body: jsonEncode({'name': ?name, 'is_private': ?isPrivate}),
      ),
    );
    return _list(body, 'update list');
  }

  Future<void> delete(int id) => _send(
    'delete list',
    (c, h) => c.delete(Uri.parse('$_base/lists/$id'), headers: h),
    json: false,
  );

  Future<void> bulkSetPrivacy(List<int> ids, {required bool isPrivate}) =>
      _bulkLists({
        'action': 'set_visibility',
        'ids': ids,
        'is_private': isPrivate,
      }, 'set list visibility');

  Future<void> bulkDelete(List<int> ids) =>
      _bulkLists({'action': 'delete', 'ids': ids}, 'delete lists');

  Future<void> _bulkLists(Map<String, Object> body, String operation) => _send(
    operation,
    (c, h) => c.post(
      Uri.parse('$_base/lists/bulk'),
      headers: h,
      body: jsonEncode(body),
    ),
  );

  /// All or nothing: one list not ours, or one series not in the library, refuses the whole call.
  Future<void> bulkUpdateLists(
    List<int> seriesIds, {
    List<int> add = const [],
    List<int> remove = const [],
  }) => _send(
    add.isEmpty ? 'remove series from list' : 'add series to list',
    (c, h) => c.post(
      Uri.parse('$_base/bulk'),
      headers: h,
      body: jsonEncode({
        'target': {'series_ids': seriesIds},
        'change': {'action': 'update_lists', 'add': add, 'remove': remove},
      }),
    ),
  );

  /// Returns every list the series is on after the change.
  Future<List<LibraryList>> setMembership(
    String seriesId,
    int listId, {
    required bool member,
  }) async {
    final uri = Uri.parse('$_base/$seriesId/lists/$listId');
    final operation = member ? 'add series to list' : 'remove series from list';
    final body = await _send(
      operation,
      (c, h) =>
          member ? c.put(uri, headers: h) : c.delete(uri, headers: h),
      json: false,
    );
    return parseDataList(_decode(body, operation), LibraryList.fromJson);
  }

  LibraryList _list(String body, String operation) {
    final data = dataObject(_decode(body, operation));
    if (data == null) {
      throw ParseException(message: '$operation response had no data');
    }
    try {
      return LibraryList.fromJson(data);
    } on FormatException catch (e, st) {
      throw ParseException(
        message: 'Failed to parse $operation response',
        originalError: e,
        stackTrace: st,
      );
    }
  }

  dynamic _decode(String body, String operation) =>
      ApiClient.decode(body, operation: operation, parse: (json) => json);

  Future<String> _send(
    String operation,
    AuthorizedRequest request, {
    bool json = true,
  }) async {
    if (!_auth().isLoggedIn) throw SessionExpiredException();
    _logger.info('Lists: $operation');
    final response = await _api.send(operation, request, json: json);
    final status = response.statusCode;
    if (status != 200) {
      _logger.severe('Lists: $operation failed. Status: $status');
      throw ApiException(
        message: 'Failed to $operation',
        statusCode: status,
        responseBody: response.body,
        code: 'REQUEST_FAILED',
      );
    }
    return response.body;
  }
}
