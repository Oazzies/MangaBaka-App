import 'dart:convert';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

/// [serverMessage] is the API's `message`, which the API documents as safe to show.
class ServerApiException extends ApiException {
  final String? serverMessage;

  ServerApiException({
    required super.message,
    required super.statusCode,
    super.responseBody,
    super.code,
    this.serverMessage,
    super.originalError,
    super.stackTrace,
  });

  factory ServerApiException.fromResponse(
    int statusCode,
    String body, {
    required String operation,
  }) {
    final (code, message) = errorEnvelope(body);
    return ServerApiException(
      message: 'Failed to $operation',
      statusCode: statusCode,
      responseBody: body,
      code: code,
      serverMessage: message,
    );
  }

  factory ServerApiException.fromApi(ApiException e) {
    if (e is ServerApiException) return e;
    final (code, message) = errorEnvelope(e.responseBody ?? '');
    return ServerApiException(
      message: e.message,
      statusCode: e.statusCode,
      responseBody: e.responseBody,
      code: code,
      serverMessage: message,
      originalError: e.originalError,
      stackTrace: e.stackTrace,
    );
  }

  /// The `code` and `message` of an error body, each null when absent or empty.
  static (String?, String?) errorEnvelope(String body) {
    String? code;
    String? message;
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        code = json['code']?.toString();
        message = json['message']?.toString();
      }
    } on FormatException {
      // An HTML error page from a proxy: keep the status, drop the body.
    }
    return (
      (code == null || code.isEmpty) ? null : code,
      (message == null || message.isEmpty) ? null : message,
    );
  }

  bool get isNotFound => statusCode == 404;

  /// A 403 with no rule named: the session lacks a scope the endpoint needs.
  bool get isMissingScope => statusCode == 403 && code == null;
}
