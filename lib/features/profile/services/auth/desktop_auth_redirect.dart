import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

typedef RedirectOutcome = ({String? code, AppException? error});

abstract final class DesktopAuthRedirect {
  /// Null for a link that is not this sign-in's redirect, such as one from an abandoned attempt.
  static RedirectOutcome? read(
    Uri uri, {
    required String redirectUri,
    required String state,
  }) {
    if (!uri.toString().startsWith(redirectUri)) return null;
    final Map<String, String> params;
    try {
      params = uri.queryParameters;
    } on FormatException {
      LoggingService.logger.warning('OAuth redirect is unreadable; ignoring it');
      return null;
    }
    if (params['state'] != state) {
      LoggingService.logger.warning(
        'State mismatch on OAuth redirect; ignoring it',
      );
      return null;
    }
    // RFC 9207: a redirect naming another issuer is a mix-up, never a code to redeem here.
    final issuer = params['iss'];
    if (issuer != null && issuer != AppConstants.authIssuer) {
      LoggingService.logger.warning('OAuth redirect from an unexpected issuer');
      return (
        code: null,
        error: AuthException(
          message: 'Authorization came from an unexpected issuer',
          code: 'ISSUER_MISMATCH',
        ),
      );
    }
    final error = params['error'];
    if (error != null) {
      LoggingService.logger.warning('OAuth redirect returned error: $error');
      return (
        code: null,
        error: error == 'access_denied'
            ? AuthCancelledException()
            : AuthException(
                message: 'Authorization failed: $error',
                code: error,
              ),
      );
    }
    final code = params['code'];
    if (code == null || code.isEmpty) return null;
    return (code: code, error: null);
  }
}
