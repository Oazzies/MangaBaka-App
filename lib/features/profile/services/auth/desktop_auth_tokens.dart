import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_health.dart';

class DesktopAuthTokens {
  static final _logger = LoggingService.logger;
  static const tokenTimeout = Duration(seconds: 30);

  static Future<TokenResponse?> refresh({
    required String clientId,
    required String redirectUri,
    required String tokenEndpoint,
    required String refreshToken,
    required List<String> scopes,
  }) async {
    _logger.info('Refreshing token on desktop...');

    final response = await _post(tokenEndpoint, {
      'grant_type': 'refresh_token',
      'client_id': clientId,
      'refresh_token': refreshToken,
      'scope': scopes.join(' '),
    });

    if (response.statusCode == 200) {
      final data = tokenBody(response.body);
      _logger.info('Token refresh successful on desktop');
      return _tokenResponse(data, scopes, fallbackRefresh: refreshToken);
    }
    _logger.severe(
      'Token refresh failed: ${response.statusCode} ${oauthError(response.body)}',
    );
    throw ApiException(
      message: 'Token refresh failed',
      statusCode: response.statusCode,
      responseBody: response.body,
    );
  }

  static Future<TokenResponse> exchangeCode({
    required String clientId,
    required String redirectUri,
    required String tokenEndpoint,
    required String code,
    required String codeVerifier,
    required List<String> scopes,
  }) async {
    final http.Response response;
    try {
      response = await _post(tokenEndpoint, {
        'grant_type': 'authorization_code',
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'code': code,
        'code_verifier': codeVerifier,
      });
    } on TimeoutException catch (e, st) {
      throw NetworkException(
        message: 'Token exchange timed out',
        code: 'TIMEOUT',
        originalError: e,
        stackTrace: st,
      );
    }
    if (response.statusCode != 200) {
      _logger.severe(
        'Token exchange failed: ${response.statusCode} ${oauthError(response.body)}',
      );
      throw ApiException(
        message: 'Token exchange failed',
        statusCode: response.statusCode,
        code: 'TOKEN_EXCHANGE_FAILED',
      );
    }
    final data = tokenBody(response.body);
    _logger.info('Token exchange successful on desktop');
    return _tokenResponse(data, scopes);
  }

  static const _healthContext = 'auth-token';

  static Future<http.Response> _post(
    String endpoint,
    Map<String, String> body,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: body,
          )
          .timeout(tokenTimeout);
      reportAuthResponse(_healthContext, response.statusCode);
      return response;
    } catch (e) {
      reportAuthError(_healthContext, e);
      rethrow;
    }
  }

  static TokenResponse _tokenResponse(
    Map<String, dynamic> data,
    List<String> requested, {
    String? fallbackRefresh,
  }) => TokenResponse(
    data['access_token'] as String,
    (data['refresh_token'] as String?) ?? fallbackRefresh,
    expiryFrom(data['expires_in']),
    data['id_token'] as String?,
    'Bearer',
    grantedScopes(data, requested),
    data,
  );

  /// The server may grant less than asked; `scope` is only omitted when it granted it all.
  static List<String> grantedScopes(
    Map<String, dynamic> data,
    List<String> requested,
  ) {
    final raw = data['scope'];
    if (raw is! String || raw.trim().isEmpty) return requested;
    return raw.trim().split(RegExp(r'\s+'));
  }

  static Map<String, dynamic> tokenBody(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('token response is not a JSON object');
    }
    final access = decoded['access_token'];
    if (access is! String || access.isEmpty) {
      throw const FormatException('token response has no access_token');
    }
    for (final key in const ['refresh_token', 'id_token']) {
      if (decoded[key] != null && decoded[key] is! String) {
        throw FormatException('token response has a non-string $key');
      }
    }
    return decoded;
  }

  static DateTime expiryFrom(Object? raw) {
    final seconds = switch (raw) {
      final num n => n.toInt(),
      final String s => int.tryParse(s) ?? 3600,
      _ => 3600,
    };
    return DateTime.now().add(Duration(seconds: seconds));
  }

  static String oauthError(String body) {
    try {
      final data = jsonDecode(body);
      if (data is Map && data['error'] is String) return data['error'];
    } on FormatException {
      // Not JSON; fall through.
    }
    return '(no OAuth error code)';
  }

  static String generateRandomString(int length) {
    const charset =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  static String generateCodeVerifier() => generateRandomString(128);

  static String generateCodeChallenge(String verifier) {
    final bytes = utf8.encode(verifier);
    final digest = sha256.convert(bytes);
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }
}
