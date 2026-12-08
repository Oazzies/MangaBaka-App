import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/profile/services/auth/desktop_auth_tokens.dart';

void main() {
  const requested = ['openid', 'library.read', 'stack.read'];

  Future<T> withServer<T>(
    Future<http.Response> Function(http.Request) handler,
    Future<T> Function() body,
  ) => http.runWithClient(body, () => MockClient(handler));

  Future exchange() => DesktopAuthTokens.exchangeCode(
    clientId: 'client',
    redirectUri: 'app://cb',
    tokenEndpoint: 'https://auth.example/token',
    code: 'code',
    codeVerifier: 'verifier',
    scopes: requested,
  );

  group('grantedScopes', () {
    test('reads the scope the server granted', () {
      expect(
        DesktopAuthTokens.grantedScopes({
          'scope': 'openid  library.read',
        }, requested),
        ['openid', 'library.read'],
      );
    });

    test('falls back to the request only when scope is absent', () {
      expect(DesktopAuthTokens.grantedScopes({}, requested), requested);
      expect(
        DesktopAuthTokens.grantedScopes({'scope': ' '}, requested),
        requested,
      );
    });
  });

  test(
    'the token exchange records the granted, not the requested, scopes',
    () async {
      final response = await withServer(
        (_) async => http.Response(
          jsonEncode({
            'access_token': 'a',
            'refresh_token': 'r',
            'expires_in': 3600,
            'scope': 'openid library.read',
          }),
          200,
        ),
        exchange,
      );

      expect(response.scopes, ['openid', 'library.read']);
    },
  );

  test(
    'a token exchange timeout is a network timeout, not a login timeout',
    () async {
      await expectLater(
        withServer((_) async => throw TimeoutException('slow'), exchange),
        throwsA(
          isA<NetworkException>().having((e) => e.code, 'code', 'TIMEOUT'),
        ),
      );
    },
  );

  test('a rejected exchange keeps its status', () async {
    await expectLater(
      withServer(
        (_) async => http.Response('{"error":"invalid_grant"}', 400),
        exchange,
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
    );
  });
}
