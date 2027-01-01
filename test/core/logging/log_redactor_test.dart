import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/logging/log_redactor.dart';

void main() {
  String r(String s) => LogRedactor.redact(s);

  test('leaves ordinary lines untouched', () {
    const line = 'search series: GET https://api.mangabaka.org/v1/series?q=one';
    expect(r(line), line);
  });

  test('masks bearer tokens but keeps the scheme', () {
    expect(
      r('Authorization: Bearer abc.DEF-123_x'),
      isNot(contains('abc.DEF')),
    );
    expect(r('header Bearer abc123'), 'header Bearer [REDACTED]');
  });

  test('masks keyed secrets in JSON, maps and query strings', () {
    final out = r(
      '{"access_token": "aaa", "refresh_token":"bbb"} '
      'client_secret=ccc&x=1 {password: ddd}',
    );
    for (final secret in ['aaa', 'bbb', 'ccc', 'ddd']) {
      expect(out, isNot(contains(secret)));
    }
    expect(out, contains('x=1'));
  });

  test('masks camelCase token keys and api-key headers', () {
    final out = r(
      '{accessToken: aaa, refreshToken: bbb, idToken: ccc, '
      'codeVerifier: ddd} {x-api-key: mb-eee, X-Api-Key=fff}',
    );
    for (final secret in ['aaa', 'bbb', 'ccc', 'ddd', 'mb-eee', 'fff']) {
      expect(out, isNot(contains(secret)));
    }
  });

  test('masks the OAuth code only as a query parameter', () {
    expect(
      r('redirect mangabaka://cb?code=SECRET&state=s'),
      'redirect mangabaka://cb?code=[REDACTED]&state=s',
    );
    const appCode = 'ApiException: Failed (Code: TIMEOUT)';
    expect(r(appCode), appCode);
  });

  test('masks bare JWTs and emails', () {
    final out = r('jwt eyJhbGciOi.eyJzdWIiOi.sig_part user me@example.com');
    expect(out, isNot(contains('eyJ')));
    expect(out, isNot(contains('me@example.com')));
  });

  test('masks what a failed database statement was given', () {
    final out = r(
      'Failed to save\nDatabaseException: Failed to save\nOriginal: '
      'SqliteException(13): while executing, database or disk is full\n'
      '  Causing statement: INSERT INTO t VALUES (?, ?), parameters: 42, my\n'
      '#1 private note\n#0      main (file.dart:1)',
    );
    expect(out, isNot(contains('private note')));
    expect(out, contains('disk is full'));
    expect(out, contains('#0      main'));
  });
}
