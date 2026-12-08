import 'package:logging/logging.dart';

/// Tracks the sync in flight, and folds every request made during it into one follow-up pass.
class LibrarySyncRuns {
  LibrarySyncRuns(this._logger);

  final Logger _logger;
  Future<void>? _active;
  Future<void>? _followUp;

  Future<void>? get active => _active;

  Future<void> track(Future<void> Function() body) {
    late final Future<void> tracked;
    tracked = () async {
      try {
        await body();
      } finally {
        if (identical(_active, tracked)) _active = null;
      }
    }();
    _active = tracked;
    return tracked;
  }

  /// A write made while a scan runs may land after its last page; one more pass picks it up.
  /// [stillWanted] is asked once the running sync ends, so a sign-out or cancel drops the pass.
  Future<void> followUp({
    required bool Function() stillWanted,
    required Future<void> Function() pass,
  }) {
    final running = _active;
    if (running == null) return pass();
    return _followUp ??= () async {
      try {
        await running;
      } catch (e) {
        _logger.fine('Sync before the follow-up pass failed: $e');
      }
      _followUp = null;
      if (stillWanted()) await pass();
    }();
  }
}
