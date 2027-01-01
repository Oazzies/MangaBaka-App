import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';

bool isTransportError(Object error) =>
    error is IOException ||
    error is TimeoutException ||
    error is http.ClientException;

/// A 4xx is an answer the app acts on; only 5xx and transport failures count as down.
void reportAuthResponse(String context, int statusCode) => reportApiOutcome(
  ok: !isServerErrorStatus(statusCode),
  context: context,
  statusCode: statusCode,
);

void reportAuthError(String context, Object error) {
  if (!isTransportError(error)) return;
  reportApiOutcome(ok: false, context: context, error: error);
}

Future<http.Response> sendReported(
  String context,
  Future<http.Response> Function() send,
) async {
  try {
    final response = await send();
    reportAuthResponse(context, response.statusCode);
    return response;
  } catch (e) {
    reportAuthError(context, e);
    rethrow;
  }
}

/// invalid_grant (HTTP 400/401) means the refresh token is dead; anything else stays retryable.
bool isInvalidGrantError(Object e) {
  if (e is ApiException) {
    return e.statusCode == 400 || e.statusCode == 401;
  }
  if (e is PlatformException) {
    final blob = '${e.code} ${e.message ?? ''} ${e.details ?? ''}'
        .toLowerCase();
    return blob.contains('invalid_grant') ||
        blob.contains('invalid_token') ||
        blob.contains(' 400') ||
        blob.contains(' 401');
  }
  return false;
}
