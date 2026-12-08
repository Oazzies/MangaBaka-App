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
}
