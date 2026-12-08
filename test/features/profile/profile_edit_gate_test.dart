import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_edit_gate.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScopedAuth extends ChangeNotifier
    with Fake
    implements ProfileAuthService {
  final Set<String> granted;

  _ScopedAuth(this.granted);

  @override
  bool get isLoggedIn => true;

  @override
  bool hasScopes(Iterable<String> required) => required.every(granted.contains);
}

ServerApiException _refused(int status, String body) =>
    ServerApiException.fromResponse(status, body, operation: 'update');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalizationService l10n;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    LocalizationService.resetForTesting();
    l10n = LocalizationService();
    await l10n.init();
  });

  tearDown(resetServiceLocator);

  test('editing needs profile.write and nothing else', () {
    expect(profileEditScopeGate.scopes, [AppConstants.profileWriteScope]);
    expect(
      profileEditScopeGate.accessOf(_ScopedAuth({'profile', 'stack.read'})),
      ScopeAccess.needsReconnect,
    );
    expect(
      profileEditScopeGate.accessOf(
        _ScopedAuth({AppConstants.profileWriteScope}),
      ),
      ScopeAccess.ready,
    );
  });

  test('the gate copy exists', () {
    for (final key in [
      profileEditScopeGate.signInTitleKey,
      profileEditScopeGate.signInBodyKey,
      profileEditScopeGate.reconnectTitleKey,
      profileEditScopeGate.reconnectBodyKey,
      profileEditScopeGate.reconnectActionKey,
    ]) {
      expect(l10n.translate(key), isNot(key));
    }
  });

  group('profileEditErrorMessage', () {
    test('a newer layout asks for a reload', () {
      final e = _refused(
        409,
        '{"status":409,"message":"Conflict","code":"newer_profile_blocks"}',
      );
      expect(isNewerProfileBlocks(e), isTrue);
      expect(
        profileEditErrorMessage(e, l10n),
        l10n.translate('profile_edit_error_newer_blocks'),
      );
    });

    test('a missing scope says to sign in again', () {
      final e = _refused(403, '{"status":403,"message":"Forbidden"}');
      expect(
        profileEditErrorMessage(e, l10n),
        l10n.translate('profile_edit_reconnect_body'),
      );
    });

    test('a validation error quotes the server', () {
      final e = _refused(
        400,
        '{"status":400,"message":"links.0: Invalid url"}',
      );
      expect(
        profileEditErrorMessage(e, l10n),
        contains('links.0: Invalid url'),
      );
      expect(
        profileEditErrorMessage(_refused(400, '<html>'), l10n),
        l10n.translate('profile_edit_error_rejected_plain'),
      );
    });

    test('server, network and rate limits use the app-wide copy', () {
      expect(
        profileEditErrorMessage(_refused(503, '{}'), l10n),
        l10n.translate('error_server'),
      );
      expect(
        profileEditErrorMessage(_refused(429, '{}'), l10n),
        l10n.translate('error_rate_limited'),
      );
      expect(
        profileEditErrorMessage(NetworkException(message: 'x'), l10n),
        l10n.translate('error_network'),
      );
    });
  });
}
