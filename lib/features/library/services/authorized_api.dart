import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/rate_limit_policy.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

typedef AuthorizedRequest =
    Future<http.Response> Function(
      http.Client client,
      Map<String, String> headers,
    );

/// One signed-in request: bearer headers, a timeout, a 429 waited out per Retry-After, and transport
/// failures as [NetworkException]. Health is reported by [ProfileAuthService.sendAuthorized].
class AuthorizedApi {
  AuthorizedApi({
    required ProfileAuthService Function() auth,
    http.Client? client,
    this.maxRateLimitRetries = 2,
    Future<void> Function(Duration)? delay,
  }) : _auth = auth,
       _client = client,
       _delay = delay ?? Future<void>.delayed;

  final ProfileAuthService Function() _auth;
  final http.Client? _client;
  final int maxRateLimitRetries;
  final Future<void> Function(Duration) _delay;

  static final _logger = LoggingService.logger;

  /// Never returns a 401: [ProfileAuthService.sendAuthorized] refreshes and retries, or throws.
  Future<http.Response> send(
    String operation,
    AuthorizedRequest request, {
    bool json = true,
  }) async {
    // Without an injected client one per request, so a test's http.runWithClient zone applies.
    final client = _client ?? http.Client();
    try {
      var response = await _once(operation, client, request, json);
      for (var attempt = 0; attempt < maxRateLimitRetries; attempt++) {
        if (response.statusCode != 429) break;
        final wait = RateLimitPolicy.rateLimitWait(response, attempt);
        if (wait == null) break;
        _logger.warning(
          '$operation: rate limited, retry ${attempt + 1}/$maxRateLimitRetries '
          'in ${wait.inMilliseconds}ms',
        );
        await _delay(wait);
        response = await _once(operation, client, request, json);
      }
      return response;
    } on AppException {
      rethrow;
    } on TimeoutException catch (e, st) {
      _logger.severe('$operation timed out', e, st);
      throw NetworkException(
        message: 'Request timed out.',
        code: 'TIMEOUT',
        originalError: e,
        stackTrace: st,
      );
    } on http.ClientException catch (e, st) {
      throw _network(operation, e, st);
    } on SocketException catch (e, st) {
      throw _network(operation, e, st);
    } on HandshakeException catch (e, st) {
      throw _network(operation, e, st);
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<http.Response> _once(
    String operation,
    http.Client client,
    AuthorizedRequest request,
    bool json,
  ) => _auth().sendAuthorized(
    (token) =>
        request(client, {
          'Authorization': 'Bearer $token',
          'User-Agent': AppConstants.userAgent,
          if (json) 'Content-Type': 'application/json',
        }).timeout(
          const Duration(seconds: AppConstants.networkTimeoutSeconds),
          onTimeout: () => throw TimeoutException('$operation timed out'),
        ),
  );

  NetworkException _network(String operation, Object e, StackTrace st) {
    _logger.severe('$operation failed: network error', e, st);
    return NetworkException(
      message: 'Network error.',
      code: 'NETWORK_ERROR',
      originalError: e,
      stackTrace: st,
    );
  }
}
