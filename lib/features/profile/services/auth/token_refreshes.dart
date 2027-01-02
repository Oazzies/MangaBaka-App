import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

/// Rotating refresh tokens: a parallel refresh would reuse a revoked token and kill the session.
class TokenRefreshes {
  TokenRefreshes(this._refresh);

  final Future<void> Function({required bool force}) _refresh;

  Future<void>? _current;
  bool _isCurrentForced = false;
  bool _isRetired = false;

  /// The one under way, if any.
  Future<void>? get current => _current;

  Future<void> run({bool force = false}) {
    if (_isRetired) {
      return Future.error(
        AuthException(message: 'Handed over', code: 'HANDED_OVER'),
      );
    }
    final current = _current;
    if (current != null && (!force || _isCurrentForced)) return current;
    final run = current == null
        ? _refresh(force: force)
        // The running check may find the token fresh; a 401 says it is not.
        : current
              .then((_) {}, onError: (Object _) {})
              .then((_) => _refresh(force: true));
    late final Future<void> tracked;
    tracked = run.whenComplete(() {
      if (identical(_current, tracked)) _current = null;
    });
    _current = tracked;
    _isCurrentForced = force;
    return tracked;
  }

  /// None starts after this.
  void retire() => _isRetired = true;
}
