part of 'profile_auth_service.dart';

Future<void> _loginImpl(ProfileAuthService self) async {
  self._logger.info('Starting OAuth2 login flow...');
  try {
    final authorizer = self._authorizer;
    if (authorizer == null &&
        (self._clientId.isEmpty || self._redirectUri.isEmpty)) {
      self._logger.severe('OAuth configuration missing from .env');
      throw AuthException(
        message:
            'Missing MANGABAKA_APP_CLIENT_ID or MANGABAKA_APP_REDIRECT_URI in .env',
        code: 'MISSING_CONFIG',
      );
    }

    final TokenResponse? response;
    if (authorizer != null) {
      response = await authorizer();
    } else if (Platform.isWindows || Platform.isLinux) {
      response = await DesktopAuthHandler.authorizeAndExchangeCode(
        clientId: self._clientId,
        redirectUri: self._redirectUri,
        authorizationEndpoint: ProfileAuthService._authorizationEndpoint,
        tokenEndpoint: ProfileAuthService._tokenEndpoint,
        scopes: AppConstants.oauthScopes,
        onBrowserOpened: () => self.awaitingBrowser.value = true,
      );
    } else {
      response = await self._appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          self._clientId,
          self._redirectUri,
          serviceConfiguration: self._serviceConfig,
          scopes: AppConstants.oauthScopes,
          promptValues: const ['consent'],
        ),
      );
    }

    if (response == null) {
      throw AuthException(
        message: 'Login failed: No response from auth server',
      );
    }

    self._logger.info('OAuth2 authorization successful. Persisting tokens...');
    await _persistTokensImpl(self, response);
    await _persistGrantedScopesImpl(self, response);
    self._hasSessionCache = true;
  } on AuthCancelledException {
    self._logger.info('Login cancelled by user');
    self.awaitingBrowser.value = false;
    rethrow;
  } catch (e, st) {
    self.awaitingBrowser.value = false;
    if (e is PlatformException &&
        (e.code == 'authorize_and_exchange_code_failed' ||
            e.code == 'user_cancelled')) {
      final msg = e.message?.toLowerCase() ?? '';
      if (msg.contains('cancelled') ||
          msg.contains('canceled') ||
          msg.contains('user')) {
        self._logger.info('Login cancelled by user');
        throw AuthCancelledException();
      }
    }
    self._logger.severe('Login flow failed', e, st);
    if (e is AppException) rethrow;
    throw AuthException(
      message: 'Login failed',
      originalError: e,
      stackTrace: st,
    );
  }

  // The tokens are stored, so sign-in succeeded even if the profile cannot be read yet.
  try {
    MbProfile? profile;
    try {
      // Not fetchProfile(): it notifies, starting a sync before the owner check.
      profile = await self._loadProfileShared();
    } on SessionExpiredException {
      rethrow;
    } catch (e, st) {
      self._logger.warning('Profile unavailable right after sign-in', e, st);
    }
    await self._owner.reconcile(profile?.id);
    self._logger.info(
      'Login complete for: ${profile?.preferredUsername ?? profile?.id ?? 'unverified account'}',
    );
  } finally {
    self.awaitingBrowser.value = false;
    self._notifyStateChanged();
  }
}

Future<void> _ensureLibraryOwnerImpl(ProfileAuthService self) async {
  if (await self._owner.isSettled()) return;
  await self._loadProfileShared();
  if (await self._owner.isSettled()) return;
  throw AuthException(
    message: 'Local library may belong to another account',
    code: 'LIBRARY_OWNER_UNVERIFIED',
  );
}

extension on ProfileAuthService {
  /// Concurrent callers share one request; does not notify listeners.
  Future<MbProfile> _loadProfileShared() => _profileLoad ??= _loadProfileImpl(
    this,
  ).whenComplete(() => _profileLoad = null);
}

Future<MbProfile> _loadProfileImpl(ProfileAuthService self) async {
  final profile = await self._network.fetchProfile(self.sendAuthorized);
  self._cachedProfile = profile;
  await self._storage.cacheProfile(profile);
  if (await self._owner.isUnverified()) {
    await self._owner.reconcile(profile.id);
  }
  return profile;
}

Future<MbProfile> _fetchProfileImpl(
  ProfileAuthService self, {
  bool forceRefresh = false,
}) {
  final cached = self._cachedProfile;
  if (!forceRefresh && cached != null) return Future.value(cached);
  return self._profileFetch ??= _fetchAndNotify(
    self,
  ).whenComplete(() => self._profileFetch = null);
}

Future<MbProfile> _fetchAndNotify(ProfileAuthService self) async {
  final before = self._cachedProfile;
  try {
    final profile = await self._loadProfileShared();
    if (!_sameProfile(before, profile)) self._notifyStateChanged();
    return profile;
  } on AppException catch (e, st) {
    self._logger.severe('Failed to fetch profile', e, st);
    rethrow;
  } catch (e, st) {
    self._logger.severe('Failed to fetch profile', e, st);
    throw AuthException(
      message: 'Failed to fetch profile',
      originalError: e,
      stackTrace: st,
    );
  }
}

bool _sameProfile(MbProfile? a, MbProfile b) =>
    a != null && jsonEncode(a.toJson()) == jsonEncode(b.toJson());

Future<void> _logoutImpl(ProfileAuthService self) async {
  try {
    await _awaitRefreshQuietly(self);
    final refresh =
        self._unsavedRefreshToken ??
        await self._storage.read(AuthStorage.kRefreshToken);
    final clientId = _clientIdOrEmpty(self);
    if (refresh != null && refresh.isNotEmpty && clientId.isNotEmpty) {
      // Sent before the local delete, but never awaited: signing out must not wait on the network.
      unawaited(self._network.revokeRefreshToken(refresh, clientId: clientId));
    }
    await self._storage.deleteAll();
    self._cachedProfile = null;
    self._grantedScopes = null;
    self._unsavedRefreshToken = null;
    self._hasSessionCache = false;

    try {
      await self._dropEdits();
    } catch (e) {
      self._logger.warning('Failed to drop unsent edits on logout: $e');
    }
    try {
      await self._clearLibrary();
      await self._owner.forget();
    } catch (e) {
      self._logger.warning('Failed to clear library on logout: $e');
    }

    self._notifyStateChanged();
  } catch (e, st) {
    self._logger.severe('Failed to logout', e, st);
    throw AuthException(
      message: 'Failed to logout',
      originalError: e,
      stackTrace: st,
    );
  }
}

String _clientIdOrEmpty(ProfileAuthService self) {
  try {
    return self._clientId;
  } catch (_) {
    // dotenv throws when .env was never loaded.
    return '';
  }
}
