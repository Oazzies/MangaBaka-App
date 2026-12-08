import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';

/// How one bulk change went across all its calls.
class LibraryBulkResult {
  final int total;
  final int succeeded;

  /// Series of the calls that failed; still selected so the user can retry them.
  final Set<String> failedIds;

  /// The first failure, for the message.
  final Object? error;

  /// The server refused a filter target because its count moved (409 `library_changed`).
  final bool conflict;

  const LibraryBulkResult({
    required this.total,
    required this.succeeded,
    this.failedIds = const {},
    this.error,
    this.conflict = false,
  });

  int get failed => total - succeeded;
  bool get allSucceeded => succeeded == total && error == null;
  bool get noneSucceeded => succeeded == 0;

  /// The l10n key for anything short of full success, or null.
  String? get problemKey {
    if (allSucceeded) return null;
    if (conflict && noneSucceeded) return 'bulk_error_library_changed';
    if (!noneSucceeded) return 'bulk_partial';
    final e = error;
    if (e is ApiException && e.statusCode == 400) {
      return e.code == 'rate_limited'
          ? 'error_rate_limited'
          : 'bulk_error_rejected';
    }
    return e == null ? 'error_generic' : ErrorMessages.keyFor(e);
  }
}
