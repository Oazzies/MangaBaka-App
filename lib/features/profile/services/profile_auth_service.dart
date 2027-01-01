import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_health.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/desktop_auth_handler.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';

part 'profile_auth_session_part.dart';
part 'profile_auth_profile_part.dart';

class ProfileAuthService extends ChangeNotifier {
  final _logger = LoggingService.logger;
  static const _authorizationEndpoint = '${AppConstants.authBaseUrl}/authorize';
  static const _tokenEndpoint = '${AppConstants.authBaseUrl}/token';
  static const _endSessionEndpoint = '${AppConstants.authBaseUrl}/end-session';

  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  final AuthStorage _storage;
  final AuthNetworkClient _network;

  final Future<TokenResponse?> Function(String refreshToken)? _refresher;
  final LibraryOwner _owner;
  final Future<TokenResponse?> Function()? _authorizer;

  ProfileAuthService({
    AuthStorage? storage,
    AuthNetworkClient? network,
    @visibleForTesting
    Future<TokenResponse?> Function(String refreshToken)? refresher,
    @visibleForTesting Future<void> Function()? clearLibrary,
    UnsentEditsDao? unsentEdits,
    @visibleForTesting Future<TokenResponse?> Function()? authorizer,
  }) : _storage = storage ?? AuthStorage(),
       _network = network ?? AuthNetworkClient(),
       _refresher = refresher,
       _owner = LibraryOwner(
         clearLibrary ?? _clearLibraryFromLocator,
         unsentEdits,
       ),
       _authorizer = authorizer;

  static Future<void> _clearLibraryFromLocator() =>
      getIt<LibraryService>().clearLibrary();

  MbProfile? _cachedProfile;
  bool _hasSessionCache = false;

  /// Null for a session from before scopes were recorded, which asked for the base scopes only.
  List<String>? _grantedScopes;

  /// A rotated refresh token that secure storage refused: the server already retired the old one.
  String? _unsavedRefreshToken;

  Future<MbProfile>? _profileLoad;
  Future<MbProfile>? _profileFetch;

  /// Only desktop sign-in can strand the user in a browser; mobile's auth sheet reports dismissal.
  final ValueNotifier<bool> awaitingBrowser = ValueNotifier(false);

  void cancelLogin() => DesktopAuthHandler.cancelPending();

  Future<void> reopenBrowser() => DesktopAuthHandler.reopenBrowser();

  bool get isLoggedIn => _hasSessionCache;
  MbProfile? get cachedProfile => _cachedProfile;

  bool hasScopes(Iterable<String> required) {
    if (!_hasSessionCache) return false;
    bool covers(List<String>? scopes) =>
        scopes != null && required.every(scopes.contains);
    return covers(_grantedScopes) || covers(_cachedProfile?.scopes);
  }
  bool get hasStackScopes => hasScopes(AppConstants.stackOauthScopes);

  /// Never asks a refresh for more than the grant: `invalid_scope` would end the session.
  @visibleForTesting
  List<String> get refreshScopes =>
      _grantedScopes ?? AppConstants.baseOauthScopes;

  String get _clientId => dotenv.env['MANGABAKA_APP_CLIENT_ID'] ?? '';
  String get _redirectUri => dotenv.env['MANGABAKA_APP_REDIRECT_URI'] ?? '';

  AuthorizationServiceConfiguration get _serviceConfig =>
      const AuthorizationServiceConfiguration(
        authorizationEndpoint: _authorizationEndpoint,
        tokenEndpoint: _tokenEndpoint,
        endSessionEndpoint: _endSessionEndpoint,
      );

  Future<void> init() async {
    _logger.info('Initializing ProfileAuthService...');
    if (!await restoreSession() || !_hasSessionCache) return;
    fetchProfile(forceRefresh: true).then(
      (_) {},
      onError: (e) {
        _logger.fine('Background profile refresh on init failed: $e');
      },
    );
  }

  /// Reads the stored session without a request. Returns false when it could not be read.
  Future<bool> restoreSession() async {
    try {
      _hasSessionCache = await hasSession();
      if (_hasSessionCache) {
        _logger.info('Found active session in storage');
        _grantedScopes = _parseScopes(
          await _storage.read(AuthStorage.kGrantedScopes),
        );
        _cachedProfile = await _storage.getCachedProfile();
        if (_cachedProfile != null) {
          await _owner.adopt(_cachedProfile!.id);
          _logger.fine(
            'Loaded cached profile for: ${_cachedProfile!.preferredUsername ?? _cachedProfile!.id}',
          );
        }
      } else {
        _logger.fine('No active session found');
      }
      return true;
    } catch (e, st) {
      // Startup must not fail on a damaged cache: the user just signs in.
      _logger.warning('Failed to load cached profile during init', e, st);
      return false;
    }
  }

  Future<bool> hasSession() async {
    final token = await _storage.read(AuthStorage.kAccessToken);
    return token != null && token.isNotEmpty;
  }

  Future<void> login() => _loginImpl(this);

  static List<String>? _parseScopes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.split(' ').where((s) => s.isNotEmpty).toList();
  }

  /// Rotating refresh tokens: a parallel refresh would reuse a revoked token and kill the session.
  Future<void>? _refreshInFlight;
  bool _refreshInFlightForced = false;

  Future<void> _refreshIfNeeded({bool force = false}) {
    if (_isRetired) {
      return Future.error(
        AuthException(message: 'Handed over', code: 'HANDED_OVER'),
      );
    }
    final current = _refreshInFlight;
    if (current != null && (!force || _refreshInFlightForced)) return current;
    final run = current == null
        ? _runRefreshImpl(this, force: force)
        // The running check may find the token fresh; a 401 says it is not.
        : current
              .then((_) {}, onError: (Object _) {})
              .then((_) => _runRefreshImpl(this, force: true));
    late final Future<void> tracked;
    tracked = run.whenComplete(() {
      if (identical(_refreshInFlight, tracked)) _refreshInFlight = null;
    });
    _refreshInFlight = tracked;
    _refreshInFlightForced = force;
    return tracked;
  }

  bool _isRetired = false;

  /// Before another part of the app takes over the session: a refresh under way is finished, and
  /// none starts after it.
  Future<void> retire() {
    _isRetired = true;
    return _awaitRefreshQuietly(this);
  }

  void _notifyStateChanged() => notifyListeners();

  /// Recovers once from a 401; never returns one, throwing [SessionExpiredException] instead.
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => _sendAuthorizedImpl(this, send);

  Future<MbProfile> fetchProfile({bool forceRefresh = false}) =>
      _fetchProfileImpl(this, forceRefresh: forceRefresh);

  Future<String> getValidAccessToken() => _getValidAccessTokenImpl(this);

  Future<void> logout() => _logoutImpl(this);

  /// The account an edit is made for, also after its session expired. Null while that of a new
  /// session is not read yet.
  Future<String?> libraryOwnerId() async {
    final id = await _owner.id();
    if (id == null && !await hasSession()) throw SessionExpiredException();
    return id;
  }

  Object get session => _owner.session;

  /// Throws while the local library may still hold another account's entries.
  Future<void> ensureLibraryOwner() => _owner.ensure(_loadProfileShared);
}
