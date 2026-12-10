import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/rate_limited_client.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_health.dart';

/// Sends [request] with a valid token, recovering from a 401 (see ProfileAuthService.sendAuthorized).
typedef AuthorizedSend =
    Future<http.Response> Function(
      Future<http.Response> Function(String token) request,
    );

class AuthNetworkClient {
  final _logger = LoggingService.logger;
  static const _meEndpoint = '${AppConstants.baseApiUrl}/my/profile';
  static const _userInfoEndpoint = '${AppConstants.authBaseUrl}/userinfo';
  static const _revokeEndpoint = '${AppConstants.authBaseUrl}/revoke';
  static const _revokeTimeout = Duration(seconds: 5);

  Future<MbProfile> fetchProfile(AuthorizedSend send) async {
    _logger.info('Fetching profile from API...');
    final results = await Future.wait([
      _attempt(send, _userInfoEndpoint, 'userinfo', MbProfile.fromUserInfo),
      _attempt(send, _meEndpoint, 'my/profile', MbProfile.fromMeResponse),
    ]);
    final userInfo = results[0];
    final me = results[1];
    for (final attempt in results) {
      if (attempt.error is SessionExpiredException) throw attempt.error!;
    }

    final userInfoProfile = userInfo.profile;
    final meProfile = me.profile;
    if (userInfoProfile != null && meProfile != null) {
      return _merge(userInfoProfile, meProfile);
    }
    if (meProfile != null) return meProfile;
    if (userInfoProfile != null) return userInfoProfile;
    throw _failure(userInfo, me);
  }

  Future<_ProfileAttempt> _attempt(
    AuthorizedSend send,
    String endpoint,
    String label,
    MbProfile Function(Map<String, dynamic>) parse,
  ) async {
    final client = RateLimitedClient(http.Client());
    try {
      final res = await send(
        (token) => client
            .get(
              Uri.parse(endpoint),
              headers: {
                'Authorization': 'Bearer $token',
                'User-Agent': AppConstants.userAgent,
              },
            )
            .timeout(
              const Duration(seconds: AppConstants.networkTimeoutSeconds),
            ),
      );
      _logger.fine('Profile fetch ($label) status: ${res.statusCode}');
      if (res.statusCode != 200) return _ProfileAttempt(status: res.statusCode);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return _ProfileAttempt(profile: parse(body));
    } catch (e) {
      _logger.warning('Failed to fetch from /$label: $e');
      return _ProfileAttempt(error: e);
    } finally {
      client.close();
    }
  }

  MbProfile _merge(MbProfile userInfo, MbProfile me) {
    final avatar = (me.avatarUrl?.isNotEmpty ?? false)
        ? me.avatarUrl
        : userInfo.avatarUrl;
    return MbProfile(
      id: me.id.isNotEmpty ? me.id : userInfo.id,
      role: me.role.isNotEmpty && me.role != 'user' ? me.role : userInfo.role,
      scopes: userInfo.scopes.isNotEmpty ? userInfo.scopes : me.scopes,
      nickname: me.nickname ?? userInfo.nickname,
      preferredUsername: me.preferredUsername ?? userInfo.preferredUsername,
      avatarUrl: avatar,
      badges: me.badges,
    );
  }

  AppException _failure(_ProfileAttempt userInfo, _ProfileAttempt me) {
    final statuses = [?userInfo.status, ?me.status];
    if (statuses.isNotEmpty) {
      return ApiException(
        message:
            'Failed to fetch profile (userinfo: ${userInfo.status ?? 'error'}, '
            'my/profile: ${me.status ?? 'error'})',
        statusCode: statuses.reduce((a, b) => a > b ? a : b),
        code: 'PROFILE_FETCH_FAILED',
      );
    }
    final error = userInfo.error ?? me.error;
    if (error is AppException) return error;
    if (error is TimeoutException) {
      return NetworkException(
        message: 'Profile request timed out.',
        code: 'TIMEOUT',
        originalError: error,
      );
    }
    if (error != null && isTransportError(error)) {
      return NetworkException(
        message: 'Network error while fetching the profile.',
        code: 'NETWORK_ERROR',
        originalError: error,
      );
    }
    return AuthException(
      message: 'Failed to fetch profile from API',
      originalError: error,
    );
  }

  /// Best effort: logging out never depends on it, so every failure is logged and dropped.
  Future<void> revokeRefreshToken(
    String refreshToken, {
    required String clientId,
  }) async {
    const context = 'auth-revoke';
    try {
      final res = await http
          .post(
            Uri.parse(_revokeEndpoint),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': AppConstants.userAgent,
            },
            body: {
              'token': refreshToken,
              'token_type_hint': 'refresh_token',
              'client_id': clientId,
            },
          )
          .timeout(_revokeTimeout);
      reportAuthResponse(context, res.statusCode);
      _logger.info('Refresh token revocation answered ${res.statusCode}');
    } catch (e) {
      reportAuthError(context, e);
      _logger.warning('Could not revoke the refresh token: $e');
    }
  }
}

class _ProfileAttempt {
  final MbProfile? profile;
  final int? status;
  final Object? error;

  const _ProfileAttempt({this.profile, this.status, this.error});
}
