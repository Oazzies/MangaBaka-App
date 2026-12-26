import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';

/// Empty sets do not narrow. A release passes with any of the picked values in each set.
class UpcomingFilter {
  final Set<String> formats;
  final Set<String> types;
  final Set<String> publishers;

  const UpcomingFilter({
    this.formats = const {},
    this.types = const {},
    this.publishers = const {},
  });

  bool get isEmpty => count == 0;
  int get count => formats.length + types.length + publishers.length;

  static Set<String> _toggled(Set<String> set, String value) => {
    for (final v in set)
      if (v != value) v,
    if (!set.contains(value)) value,
  };

  UpcomingFilter toggleFormat(String value) => UpcomingFilter(
    formats: _toggled(formats, value),
    types: types,
    publishers: publishers,
  );

  UpcomingFilter toggleType(String value) => UpcomingFilter(
    formats: formats,
    types: _toggled(types, value),
    publishers: publishers,
  );

  UpcomingFilter togglePublisher(String value) => UpcomingFilter(
    formats: formats,
    types: types,
    publishers: _toggled(publishers, value),
  );

  bool matches(UpcomingRelease release, UpcomingData data) =>
      (formats.isEmpty || release.formats.any(formats.contains)) &&
      (types.isEmpty ||
          types.contains(data.seriesOf(release.work)?.type ?? '')) &&
      (publishers.isEmpty ||
          release.works.any((w) => publishers.contains(w.publisher)));

  /// Matches the English or the site's title, the publisher, or an ISBN.
  static bool matchesQuery(
    UpcomingRelease release,
    UpcomingData data,
    String query,
  ) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    if (words.isEmpty) return true;
    final haystack = [
      data.titleOf(release.work),
      data.seriesOf(release.work)?.title ?? '',
      for (final w in release.works) ...[w.publisher, w.subTitle, w.isbn],
    ].join('\n').toLowerCase();
    final isbn = query.replaceAll(RegExp(r'[\s-]'), '');
    return words.every(haystack.contains) ||
        (isbn.length >= 8 && haystack.contains(isbn));
  }
}

/// The values the loaded releases offer, most common first, with how many releases carry each.
class UpcomingFilterOptions {
  final Map<String, int> formats;
  final Map<String, int> types;
  final Map<String, int> publishers;

  const UpcomingFilterOptions._(this.formats, this.types, this.publishers);

  factory UpcomingFilterOptions.of(
    Iterable<UpcomingRelease> releases,
    UpcomingData data,
  ) {
    final formats = <String, int>{};
    final types = <String, int>{};
    final publishers = <String, int>{};
    void count(Map<String, int> into, String value) {
      if (value.isNotEmpty) into[value] = (into[value] ?? 0) + 1;
    }

    for (final r in releases) {
      for (final f in r.formats) {
        count(formats, f);
      }
      count(types, data.seriesOf(r.work)?.type ?? '');
      for (final p in {for (final w in r.works) w.publisher}) {
        count(publishers, p);
      }
    }
    return UpcomingFilterOptions._(
      _ranked(formats),
      _ranked(types),
      _ranked(publishers),
    );
  }

  static Map<String, int> _ranked(Map<String, int> counts) {
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return Map.fromEntries(entries);
  }
}
