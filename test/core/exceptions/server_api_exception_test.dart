import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';

void main() {
  test('reads the code and message of the API error envelope', () {
    final e = ServerApiException.fromResponse(
      409,
      '{"status":409,"code":"stale_token","message":"Reload and try again"}',
      operation: 'save profile',
    );
    expect(e.statusCode, 409);
    expect(e.code, 'stale_token');
    expect(e.serverMessage, 'Reload and try again');
    expect(e.message, 'Failed to save profile');
    expect(e.isMissingScope, isFalse);
  });

  test('keeps the status when the body is not JSON', () {
    final e = ServerApiException.fromResponse(
      502,
      '<html>Bad gateway</html>',
      operation: 'fetch profile',
    );
    expect(e.statusCode, 502);
    expect(e.code, isNull);
    expect(e.serverMessage, isNull);
  });

  test('a 403 naming no rule is a missing scope', () {
    expect(
      ServerApiException.fromResponse(403, '{}', operation: 'x').isMissingScope,
      isTrue,
    );
    expect(
      ServerApiException.fromResponse(
        403,
        '{"code":"banned"}',
        operation: 'x',
      ).isMissingScope,
      isFalse,
    );
  });

  test('a 404 is not found', () {
    expect(
      ServerApiException.fromResponse(
        404,
        '{"status":404,"message":"User not found"}',
        operation: 'fetch user profile',
      ).isNotFound,
      isTrue,
    );
  });

  test('wraps a plain ApiException without losing its body', () {
    final e = ServerApiException.fromApi(
      ApiException(
        message: 'Failed to fetch user profile',
        statusCode: 404,
        responseBody: '{"message":"User not found"}',
        code: 'REQUEST_FAILED',
      ),
    );
    expect(e.isNotFound, isTrue);
    expect(e.serverMessage, 'User not found');
    expect(e.message, 'Failed to fetch user profile');
  });
}
