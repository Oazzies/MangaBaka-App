import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_registrar.dart';
import 'package:mangabaka_app/features/profile/services/auth/desktop_auth_redirect.dart';
import 'package:mangabaka_app/features/profile/services/auth/desktop_auth_tokens.dart';

class DesktopAuthHandler {
  static final _logger = LoggingService.logger;
  static const _signInTimeout = Duration(minutes: 5);

  /// Closing the browser tab tells the app nothing, so our own UI must be able to end the wait.
  static Completer<String?>? _pending;
  static Uri? _pendingAuthUri;

  static void cancelPending() {
    final pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(AuthCancelledException());
    }
  }

  static Future<void> reopenBrowser() async {
    final uri = _pendingAuthUri;
    if (uri != null) await ExternalLinks.open(uri);
  }

  static Future<void> registerProtocol(String scheme) async {
    if (Platform.isWindows) {
      await DeepLinkRegistrar.registerWindows(scheme);
    } else if (Platform.isLinux) {
      await DeepLinkRegistrar.registerLinux(scheme);
    }
  }

  static Future<TokenResponse?> authorizeAndExchangeCode({
    required String clientId,
    required String redirectUri,
    required String authorizationEndpoint,
    required String tokenEndpoint,
    required List<String> scopes,
    VoidCallback? onBrowserOpened,
  }) async {
    final scheme = Uri.parse(redirectUri).scheme;
    if (scheme.isNotEmpty) {
      await registerProtocol(scheme);
    }

    final appLinks = AppLinks();

    final codeVerifier = DesktopAuthTokens.generateCodeVerifier();
    final codeChallenge = DesktopAuthTokens.generateCodeChallenge(codeVerifier);
    final state = DesktopAuthTokens.generateRandomString(16);

    final authUri = Uri.parse(authorizationEndpoint).replace(
      queryParameters: {
        'response_type': 'code',
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'scope': scopes.join(' '),
        'state': state,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'prompt': 'consent',
      },
    );

    _logger.info('Opening browser for desktop OAuth sign-in');

    // Listen before launching; abandon any waiting sign-in so its cleanup cannot clobber this one.
    cancelPending();
    final completer = Completer<String?>();
    _pending = completer;
    _pendingAuthUri = authUri;

    final sub = appLinks.uriLinkStream.listen(
      (uri) {
        _logger.fine(
          'Received App Link: ${uri.scheme}://${uri.host}${uri.path}',
        );
        final outcome = DesktopAuthRedirect.read(
          uri,
          redirectUri: redirectUri,
          state: state,
        );
        if (outcome == null || completer.isCompleted) return;
        final error = outcome.error;
        if (error != null) {
          completer.completeError(error);
        } else {
          completer.complete(outcome.code);
        }
      },
      onError: (Object err) {
        _logger.severe('AppLinks error: $err');
        if (!completer.isCompleted) completer.completeError(err);
      },
    );

    try {
      // Inside the try so a failed launch still cancels the subscription and pending state.
      if (!await ExternalLinks.open(authUri)) {
        throw AuthException(
          message: 'Could not launch the browser for sign-in',
          code: 'BROWSER_LAUNCH_FAILED',
        );
      }
      onBrowserOpened?.call();

      final String? code;
      try {
        code = await completer.future.timeout(_signInTimeout);
      } on TimeoutException {
        _logger.warning('OAuth login timed out');
        throw AuthException(message: 'Login timed out', code: 'LOGIN_TIMEOUT');
      }
      await sub.cancel();
      if (code == null) return null;

      _logger.info('OAuth code received, exchanging for tokens...');
      return await DesktopAuthTokens.exchangeCode(
        clientId: clientId,
        redirectUri: redirectUri,
        tokenEndpoint: tokenEndpoint,
        code: code,
        codeVerifier: codeVerifier,
        scopes: scopes,
      );
    } catch (e, st) {
      _logger.warning('OAuth login flow interrupted', e, st);
      rethrow;
    } finally {
      await sub.cancel();
      if (identical(_pending, completer)) {
        _pending = null;
        _pendingAuthUri = null;
      }
    }
  }

  static Future<TokenResponse?> refresh({
    required String clientId,
    required String redirectUri,
    required String tokenEndpoint,
    required String refreshToken,
    required List<String> scopes,
  }) => DesktopAuthTokens.refresh(
    clientId: clientId,
    redirectUri: redirectUri,
    tokenEndpoint: tokenEndpoint,
    refreshToken: refreshToken,
    scopes: scopes,
  );
}
