import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/services/auth/desktop_auth_redirect.dart';

void main() {
  const redirect = 'app://cb';

  RedirectOutcome? read(String link) => DesktopAuthRedirect.read(
    Uri.parse(link),
    redirectUri: redirect,
    state: 's',
  );

  test('returns the code from this sign-in redirect', () {
    expect(
      read('app://cb?code=abc&state=s&iss=https://mangabaka.org/auth')?.code,
      'abc',
    );
    expect(read('app://cb?code=abc&state=s')?.code, 'abc');
  });

  test('ignores other links and stale attempts', () {
    expect(read('mangabaka://series/1'), isNull);
    expect(read('app://cb?code=abc&state=old'), isNull);
  });

  test('ignores a redirect with a broken escape', () {
    expect(read('app://cb?code=abc&state=%FF'), isNull);
    expect(read('app://cb?code=%E0%A4%A&state=s'), isNull);
  });

  test('refuses a redirect from another issuer', () {
    final outcome = read('app://cb?code=abc&state=s&iss=https://evil.example');

    expect(outcome?.code, isNull);
    expect(
      outcome?.error,
      isA<AuthException>().having((e) => e.code, 'code', 'ISSUER_MISMATCH'),
    );
  });

  test('a declined consent is a cancellation', () {
    expect(
      read('app://cb?error=access_denied&state=s')?.error,
      isA<AuthCancelledException>(),
    );
  });
}
