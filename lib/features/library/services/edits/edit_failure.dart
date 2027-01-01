import 'dart:io';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

/// What a failed attempt to send an edit says about that edit.
abstract final class EditFailure {
  /// A verdict on the edit itself. Anything else, as a 403 of a firewall, says nothing of it.
  static bool isRefusal(Object error) =>
      error is ApiException &&
      const {400, 404, 409, 422}.contains(error.statusCode);

  /// The entry left the account, and the next sync takes it from the device.
  static bool isGone(Object error) =>
      error is ApiException && error.statusCode == 404;

  /// By the server or something before it, and not for being busy.
  static bool isTurnedDown(Object error) =>
      error is ApiException &&
      error.statusCode < 500 &&
      error.statusCode != 408 &&
      error.statusCode != 429;

  /// Sure that the server changed nothing: it said so, or no connection came about.
  static bool neverArrived(Object error) => switch (error) {
    ApiException(:final statusCode) =>
      statusCode >= 300 && statusCode < 500 && statusCode != 408,
    AuthException() || SessionExpiredException() => true,
    NetworkException(originalError: SocketException(:final message)) =>
      message.startsWith('Failed host lookup') ||
          message.startsWith('Connection failed'),
    NetworkException(originalError: HandshakeException()) => true,
    _ => false,
  };
}
