import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/rate_limit_policy.dart';
import 'package:mangabaka_app/core/network/rate_limited_client.dart';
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
    Duration timeout = const Duration(
      seconds: AppConstants.networkTimeoutSeconds,
    ),
  }) async {
    // Without an injected client one per request, so a test's http.runWithClient zone applies.
    final inner = _client ?? http.Client();
    final client = RateLimitedClient(inner);
    try {
      return await RateLimitPolicy.retrying(
        () => _once(operation, client, request, json, timeout),
        operation: operation,
        maxRetries: maxRateLimitRetries,
        delay: _delay,
        log: _logger.warning,
        // A 503 on a write is the server's answer, not a cue to send it again.
        accept: (r) => r.statusCode != 429,
      );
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
      if (_client == null) inner.close();
    }
  }

  Future<http.Response> _once(
    String operation,
    http.Client client,
    AuthorizedRequest request,
    bool json,
    Duration timeout,
  ) => _auth().sendAuthorized(
    (token) =>
        request(client, {
          'Authorization': 'Bearer $token',
          'User-Agent': AppConstants.userAgent,
          if (json) 'Content-Type': 'application/json',
        }).timeout(
          timeout,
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
