part of 'profile_auth_service.dart';

Future<void> _runRefreshImpl(
  ProfileAuthService self, {
  bool force = false,
}) async {
  await self._owner.signInDone;
  final session = self._owner.session;
  // What becomes of the refresh then says nothing of the tokens now stored.
  bool isOutdated() => session != self._owner.session;
  if (!force) {
    final expRaw = await self._storage.read(AuthStorage.kAccessTokenExp);
    if (expRaw == null) {
      self._logger.fine(
        'No token expiration found, assuming refresh not needed',
      );
      return;
    }

    final exp = DateTime.tryParse(expRaw);
    if (exp == null) return;

    final now = DateTime.now().toUtc();
    final threshold = exp.subtract(const Duration(minutes: 5));

    if (now.isBefore(threshold)) {
      self._logger.fine('Access token still valid. Expires at: $exp');
      return;
    }
  }

  self._logger.info(
    force
        ? 'Access token rejected by the server. Attempting refresh...'
        : 'Access token expiring soon or already expired. Attempting refresh...',
  );
  final refreshToken =
      self._unsavedRefreshToken ??
      await self._storage.read(AuthStorage.kRefreshToken);
  if (isOutdated()) return self._owner.signInDone;
  if (refreshToken == null || refreshToken.isEmpty) {
    self._logger.warning('No refresh token available to perform refresh');
    await _clearSessionImpl(self, session);
    throw SessionExpiredException();
  }

  TokenResponse? response;
  try {
    response = await (self._refresher ?? self._platformRefresh)(refreshToken);
  } catch (e, st) {
    if (isOutdated()) return self._owner.signInDone;
    self._logger.severe('Token refresh failed', e, st);
    if (isInvalidGrantError(e)) {
      await _clearSessionImpl(self, session);
      throw SessionExpiredException(originalError: e, stackTrace: st);
    }
    throw AuthException(
      message: 'Failed to refresh tokens',
      originalError: e,
      stackTrace: st,
    );
  }

  if (isOutdated()) return self._owner.signInDone;
  if (response == null) {
    throw AuthException(
      message: 'Token refresh failed: No response from auth server',
    );
  }

  self._logger.info('Token refresh successful');
  final renewed = response;
  await self._owner.changeTokens(
    session,
    () => _persistTokensImpl(self, renewed),
  );
}

const _authorizedContext = 'authorized';

Future<http.Response> _sendAuthorizedImpl(
  ProfileAuthService self,
  Future<http.Response> Function(String token) send,
) async {
  final token = await self.getValidAccessToken();
  final session = self._owner.session;
  final response = await sendReported(_authorizedContext, () => send(token));
  if (response.statusCode != 401) return response;

  self._logger.warning('Request rejected with 401; refreshing the session');
  final fresh = await _recoverFromUnauthorizedImpl(self, token);
  final retried = await sendReported(_authorizedContext, () => send(fresh));
  if (retried.statusCode != 401) return retried;

  self._logger.severe('Request rejected with 401 after a token refresh');
  // A refresh finishing after the clear would write its tokens back and resurrect the session.
  await _awaitRefreshQuietly(self);
  await _clearSessionImpl(self, session);
  throw SessionExpiredException();
}

Future<String> _recoverFromUnauthorizedImpl(
  ProfileAuthService self,
  String rejected,
) async {
  final inFlight = self._refreshInFlight;
  if (inFlight != null) await inFlight;

  var token = await self._storage.read(AuthStorage.kAccessToken);
  if (token == null || token.isEmpty) throw SessionExpiredException();
  if (token != rejected) return token;

  await self._refreshIfNeeded(force: true);
  token = await self._storage.read(AuthStorage.kAccessToken);
  if (token == null || token.isEmpty) throw SessionExpiredException();
  return token;
}

Future<void> _awaitRefreshQuietly(ProfileAuthService self) async {
  final inFlight = self._refreshInFlight;
  if (inFlight == null) return;
  try {
    await inFlight;
  } catch (e) {
    self._logger.fine('Ignoring in-flight refresh error: $e');
  }
}

Future<void> _clearSessionImpl(ProfileAuthService self, Object session) =>
    self._owner.changeTokens(session, () async {
      try {
        await self._storage.deleteAll();
      } catch (e) {
        self._logger.warning(
          'Failed to clear storage during session expiry: $e',
        );
      }
      self._cachedProfile = null;
      self._grantedScopes = null;
      self._unsavedRefreshToken = null;
      self._hasSessionCache = false;
      self._notifyStateChanged();
    });

Future<String> _getValidAccessTokenImpl(ProfileAuthService self) async {
  try {
    await self._refreshIfNeeded();
    final token = await self._storage.read(AuthStorage.kAccessToken);
    if (token == null || token.isEmpty) {
      throw AuthException(message: 'Not logged in', code: 'NOT_LOGGED_IN');
    }
    return token;
  } on AppException catch (e, st) {
    self._logger.severe('Failed to get valid access token', e, st);
    rethrow;
  } catch (e, st) {
    self._logger.severe('Failed to get valid access token', e, st);
    throw AuthException(
      message: 'Failed to get valid access token',
      originalError: e,
      stackTrace: st,
    );
  }
}

Future<void> _persistGrantedScopesImpl(
  ProfileAuthService self,
  TokenResponse response,
) async {
  final granted = (response.scopes?.isNotEmpty ?? false)
      ? response.scopes!
      : AppConstants.oauthScopes;
  self._grantedScopes = List.unmodifiable(granted);
  try {
    await self._storage.write(AuthStorage.kGrantedScopes, granted.join(' '));
  } catch (e) {
    self._logger.warning('Could not record granted scopes: $e');
  }
}

Future<void> _persistTokensImpl(
  ProfileAuthService self,
  TokenResponse response,
) async {
  try {
    await self._storage.saveTokens(response);
    self._unsavedRefreshToken = null;
  } on AuthException catch (e) {
    if (e.code == AuthStorage.refreshNotSavedCode) {
      self._unsavedRefreshToken = response.refreshToken;
    }
    rethrow;
  }
}

extension on ProfileAuthService {
  Future<TokenResponse?> _platformRefresh(String refreshToken) {
    if (Platform.isWindows || Platform.isLinux) {
      return DesktopAuthHandler.refresh(
        clientId: _clientId,
        redirectUri: _redirectUri,
        tokenEndpoint: ProfileAuthService._tokenEndpoint,
        refreshToken: refreshToken,
        scopes: refreshScopes,
      );
    }
    return _appAuth.token(
      TokenRequest(
        _clientId,
        _redirectUri,
        serviceConfiguration: _serviceConfig,
        refreshToken: refreshToken,
        scopes: refreshScopes,
      ),
    );
  }
}
