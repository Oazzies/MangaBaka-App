class LibraryBatchAddResult {
  const LibraryBatchAddResult({
    this.added = const {},
    this.skipped = const {},
    this.failed = const {},
  });

  final Set<String> added;

  /// Already on the account, so left untouched.
  final Set<String> skipped;

  /// Never accepted: a request failed after earlier ones went through.
  final Set<String> failed;

  bool get isEmpty => added.isEmpty && skipped.isEmpty && failed.isEmpty;
  bool get anyAccepted => added.isNotEmpty || skipped.isNotEmpty;

  LibraryBatchAddResult operator +(LibraryBatchAddResult other) =>
      LibraryBatchAddResult(
        added: {...added, ...other.added},
        skipped: {...skipped, ...other.skipped},
        failed: {...failed, ...other.failed},
      );
}
