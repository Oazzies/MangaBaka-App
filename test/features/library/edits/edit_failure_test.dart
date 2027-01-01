import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_failure.dart';

void main() {
  test('only an answer of the server counts as a refusal', () {
    expect(EditFailure.isRefusal(DatabaseException(message: 'full')), isFalse);
    expect(EditFailure.isRefusal(StateError('bug')), isFalse);
    expect(
      EditFailure.isRefusal(ApiException(message: '', statusCode: 400)),
      isTrue,
    );
  });

  test('an edit may have arrived unless the connection never came about', () {
    NetworkException lost(Object cause) =>
        NetworkException(message: '', originalError: cause);
    for (final (error, neverArrived) in [
      (lost(const SocketException('Failed host lookup: host')), true),
      (lost(const SocketException('Connection failed')), true),
      (lost(const SocketException('Connection reset by peer')), false),
      (lost(http.ClientException('Connection closed')), false),
      (NetworkException(message: '', code: 'TIMEOUT'), false),
      (lost(const HandshakeException()), true),
      (SessionExpiredException(), true),
      (ApiException(message: '', statusCode: 204), false),
      (ApiException(message: '', statusCode: 302), true),
      (ApiException(message: '', statusCode: 408), false),
      (ApiException(message: '', statusCode: 502), false),
    ]) {
      expect(EditFailure.neverArrived(error), neverArrived, reason: '$error');
    }
  });
}
