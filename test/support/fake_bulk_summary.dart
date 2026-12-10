import 'fixtures.dart';

/// Counts the populated fixture library the way the server would: raw states, no folding.
(int, Object?) fakeBulkSummary(Uri uri) {
  final q = uri.queryParametersAll;
  final members = Fixtures.libraryListMembers(Fixtures.populatedLibrarySize);
  bool within(String key, String value) =>
      !q.containsKey(key) || q[key]!.contains(value);
  bool onList(String seriesId) =>
      !q.containsKey('list') ||
      (members[seriesId] ?? const {}).any((l) => q['list']!.contains('$l'));
  final matched = Fixtures.library(Fixtures.populatedLibrarySize).where(
    (e) =>
        within('state', e.state) &&
        within('content_rating', e.series.contentRating) &&
        within('type', e.series.type) &&
        within('status', e.series.status) &&
        onList(e.series.id),
  );
  final counts = <int, int>{};
  for (final e in matched) {
    for (final l in members[e.series.id] ?? const <int>{}) {
      counts[l] = (counts[l] ?? 0) + 1;
    }
  }
  return (
    200,
    {
      'status': 200,
      'data': {
        'matched': matched.length,
        'lists': [
          for (final c in counts.entries)
            {'id': c.key, 'series_count': c.value},
        ],
      },
    },
  );
}
