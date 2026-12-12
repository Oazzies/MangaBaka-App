import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppConstants {
  static const String appName = 'MangaBaka';

  /// Read from the bundled pubspec.yaml at startup, so a version bump only touches the pubspec.
  static String get appVersion => _appVersion;
  static String _appVersion = '';

  static Future<void> loadAppVersion([AssetBundle? bundle]) async {
    final pubspec = await (bundle ?? rootBundle).loadString('pubspec.yaml');
    _appVersion = parsePubspecVersion(pubspec) ?? '';
  }

  /// The `version:` value without its `+build` number.
  static String? parsePubspecVersion(String pubspec) => RegExp(
    r'^version:\s*([^\s+]+)',
    multiLine: true,
  ).firstMatch(pubspec)?.group(1);

  static const String baseApiUrl = 'https://api.mangabaka.org/v1';
  static const String baseApiUrlV2 = 'https://api.mangabaka.org/v2';

  static const String githubOwner = 'Oazzies';
  static const String githubRepo = 'MangaBaka-App';
  static const String githubReleasesApi =
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases';
  static const String authBaseUrl = 'https://mangabaka.org/auth/oauth2';
  static const String authIssuer = 'https://mangabaka.org/auth';
  static String get userAgent =>
      '$appName/$appVersion (oazziesmail@gmail.com)';
  static const int networkTimeoutSeconds = 30;
  static const int maxRetries = 3;

  static const int defaultPageLimit = 20;
  static const int libraryPageLimit = 100; // API max
  static const int libraryMaxPages = 10000; // API max
  static const double scrollThresholdPx = 100;

  static const double horizontalPadding = 16.0;
  static const double verticalPadding = 16.0;
  static const double cardRadius = 20.0;
  static const double largeRadius = 24.0;
  static const double denseRadius = 14.0;
  static const double pillRadius = 999.0;

  static const Duration shortAnimationDuration = Duration(milliseconds: 200);
  static const Duration mediumAnimationDuration = Duration(milliseconds: 500);

  static const Set<String> libraryStates = {
    'reading',
    'paused',
    'completed',
    'plan_to_read',
    'dropped',
    'rereading',
    'considering',
  };

  /// Scopes every session has asked for since sign-in first shipped.
  static const List<String> baseOauthScopes = [
    'openid',
    'profile',
    'library.read',
    'library.write',
    'offline_access',
  ];

  /// Added to MangaBaka 2026-10-13; older sessions lack them until the user signs in again.
  static const List<String> stackOauthScopes = ['stack.read', 'stack.write'];

  static const String profileWriteScope = 'profile.write';

  /// Without it `/v1/my/profile` answers an empty `badges` list.
  static const String badgesScope = 'badges';

  /// What a new sign-in asks for.
  static const List<String> oauthScopes = [
    ...baseOauthScopes,
    ...stackOauthScopes,
    profileWriteScope,
    badgesScope,
  ];

  static const String prefixStorageKey = 'mangabaka_app_';
  static const String libraryCursorKey =
      '${prefixStorageKey}library_changes_cursor';
  static const String lastSyncKey = '${prefixStorageKey}last_sync';
  static const String userPreferencesKey = '${prefixStorageKey}preferences';

  static const Duration debounceDelay = Duration(milliseconds: 500);

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}
