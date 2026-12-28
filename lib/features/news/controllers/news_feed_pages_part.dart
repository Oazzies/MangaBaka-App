part of 'news_feed_controller.dart';

class _Pages {
  final List<News> items = [];
  final Set<String> _ids = {};
  int next = 1;
  bool hasMore = true;

  /// Page one has yet to be loaded, or a refresh of another kind outdated it.
  bool isStale = true;

  /// The next page. Page one takes the place of what a cache or another kind put here.
  void take(List<News> page, {required int limit}) {
    if (next == 1) {
      replace(page);
      isStale = false;
    } else {
      _add(page);
    }
    hasMore = page.length >= limit;
    next++;
  }

  void replace(List<News> page) {
    items.clear();
    _ids.clear();
    _add(page);
  }

  void _add(List<News> page) {
    for (final n in page) {
      if (_ids.add(n.id)) items.add(n);
    }
  }
}

List<NewsDay> _daysOf(List<News> items) {
  final days = <DateTime?, List<News>>{};
  for (final n in items) {
    (days[n.day] ??= []).add(n);
  }
  return [
    for (final MapEntry(:key, :value) in days.entries) (day: key, items: value),
  ];
}
