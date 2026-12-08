/// Tickets for overlapping loads: only the newest one may apply its result.
class LatestRequest {
  int _current = 0;

  int begin() => ++_current;

  bool isCurrent(int ticket) => ticket == _current;

  /// Makes every ticket handed out so far stale, e.g. on logout or reset.
  void invalidate() => _current++;
}
