import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';

class StackApiException extends ServerApiException {
  StackApiException({
    required super.message,
    required super.statusCode,
    super.responseBody,
    super.code,
    super.serverMessage,
    super.originalError,
    super.stackTrace,
  });

  factory StackApiException.fromResponse(
    int statusCode,
    String body, {
    required String operation,
  }) {
    final (code, message) = ServerApiException.errorEnvelope(body);
    return StackApiException(
      message: 'Failed to $operation',
      statusCode: statusCode,
      responseBody: body,
      code: code,
      serverMessage: message,
    );
  }

  factory StackApiException.fromApi(ApiException e) => e is StackApiException
      ? e
      : StackApiException.fromResponse(
          e.statusCode,
          e.responseBody ?? '',
          operation: e.message.replaceFirst('Failed to ', ''),
        );

  bool get isStaleToken => code == StackErrorCode.staleToken;
}

String stackErrorMessage(Object error, LocalizationService l10n) {
  if (error is StackApiException) {
    final code = error.code;
    if (code != null && StackErrorCode.known.contains(code)) {
      return l10n.translate('stacks_error_$code');
    }
    if (error.isMissingScope) return l10n.translate('stacks_reconnect_body');
    if (error.isNotFound) return l10n.translate('stacks_error_not_found');
    final server = error.serverMessage;
    if (server != null) return server;
  }
  if (error is SessionExpiredException) {
    return l10n.translate('stacks_error_session_expired');
  }
  if (error is NetworkException) return l10n.translate('stacks_error_network');
  return l10n.translate('stacks_error_generic');
}
