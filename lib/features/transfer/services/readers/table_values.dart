import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// The spellings people's own files use for ids, dates, yes and no.
abstract final class TableValues {
  static String text(Object? raw) => switch (raw) {
    null => '',
    final List<Object?> list =>
      list.map(text).where((t) => t.isNotEmpty).join(', '),
    final Map<Object?, Object?> _ => '',
    _ => '$raw'.trim(),
  };

  static List<String> split(Object? raw) => switch (raw) {
    final List<Object?> list => [
      for (final item in list)
        if (text(item) case final t when t.isNotEmpty) t,
    ],
    _ => [
      for (final part in _parts(text(raw)))
        if (part.trim().isNotEmpty) part.trim(),
    ],
  };

  static Iterable<String> _parts(String text) => !text.contains('|')
      ? text.split(',')
      : RegExp(r'(?:\\[\\|]|[^|])+')
            .allMatches(text)
            .map(
              (m) => m
                  .group(0)!
                  .replaceAllMapped(RegExp(r'\\([\\|])'), (m) => m.group(1)!),
            );

  /// The cell [split] reads back as [names], whatever is in them.
  static String join(List<String> names) {
    final cell = names
        .map((n) => n.replaceAllMapped(RegExp(r'[\\|]'), (m) => '\\${m[0]}'))
        .join('|');
    // Without a | the comma or backslash of a single name would be read as something else.
    return cell.contains(RegExp(r'[,\\]')) && !cell.contains('|')
        ? '$cell|'
        : cell;
  }

  static final _links = <TrackerSite, RegExp>{
    TrackerSite.aniList: RegExp(r'anilist\.co/manga/(\d+)'),
    TrackerSite.myAnimeList: RegExp(r'myanimelist\.net/manga/(\d+)'),
    TrackerSite.mangaUpdates: RegExp(
      r'mangaupdates\.com/series/([0-9a-z]+)(?![0-9a-z.])',
    ),
    TrackerSite.kitsu: RegExp(r'kitsu\.(?:io|app)/manga/(\d+)'),
    TrackerSite.animePlanet: RegExp(r'anime-planet\.com/manga/([a-z0-9-]+)'),
  };

  static final _mangaBaka = RegExp(r'mangabaka\.(?:org|dev)/(?:series/)?(\d+)');

  /// Every tracker page linked in [raw].
  static Map<TrackerSite, String> idsIn(Object? raw) {
    final value = text(raw);
    if (!value.contains('.')) return const {};
    return {
      for (final MapEntry(key: site, value: pattern) in _links.entries)
        if (pattern.firstMatch(value)?.group(1) case final String id) site: id,
    };
  }

  static int? mangaBakaId(Object? raw) {
    final value = text(raw);
    return positiveInt(value) ??
        positiveInt(_mangaBaka.firstMatch(value)?.group(1));
  }

  static int? positiveInt(Object? raw) {
    final n = raw is int ? raw : int.tryParse(text(raw));
    return n == null || n <= 0 || n > 0x7fffffff ? null : n;
  }

  /// [raw] as an id of [site], given bare or as a link to its page.
  static String? siteId(TrackerSite site, Object? raw) {
    final value = text(raw);
    if (value.contains('.')) return idsIn(value)[site];
    return switch (site) {
      TrackerSite.mangaUpdates => mangaUpdatesCode(value),
      TrackerSite.animePlanet =>
        RegExp(r'^[a-z0-9-]+$').hasMatch(value) ? value : null,
      _ => positiveInt(value)?.toString(),
    };
  }

  /// MangaUpdates exports its long number, while its links and MangaBaka use the same number in
  /// base 36.
  static String? mangaUpdatesCode(Object? raw) {
    final value = text(raw).toLowerCase();
    if (!RegExp(r'^[0-9a-z]+$').hasMatch(value)) return null;
    final number = int.tryParse(value);
    if (number == null) return value;
    // The numeric ids have ten or more digits; a shorter one is already a code.
    return value.length < 9 ? value : number.toRadixString(36);
  }

  static bool? yesNo(Object? raw) => switch (text(raw).toLowerCase()) {
    'yes' || 'y' || 'true' || '1' || 'x' || 'private' || 'hidden' => true,
    'no' || 'n' || 'false' || '0' || 'public' => false,
    _ => null,
  };

  static int? priority(Object? raw) => switch (text(raw).toLowerCase()) {
    'low' => 10,
    'medium' || 'normal' => 20,
    'high' => 30,
    final other => int.tryParse(other),
  };

  static final _iso = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})(?:[T ].*)?$');
  static final _slash = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})$');
  static final _unix = RegExp(r'^\d{9,13}$');

  /// Any known spelling as `YYYY-MM-DD`; validity is left to the entry model.
  static String? day(Object? raw, {bool monthFirst = false}) {
    final value = text(raw);
    String join(String y, String m, String d) =>
        '$y-${m.padLeft(2, '0')}-${d.padLeft(2, '0')}';

    if (_iso.firstMatch(value) case final m?) {
      return join(m.group(1)!, m.group(2)!, m.group(3)!);
    }
    if (_slash.firstMatch(value) case final m?) {
      final (first, second) = (m.group(1)!, m.group(2)!);
      return monthFirst
          ? join(m.group(3)!, first, second)
          : join(m.group(3)!, second, first);
    }
    if (_unix.hasMatch(value)) {
      final n = int.parse(value);
      return epochDay(value.length >= 12 ? n : n * 1000);
    }
    return null;
  }

  static String? epochDay(int milliseconds) => milliseconds <= 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          milliseconds,
          isUtc: true,
        ).toIso8601String().substring(0, 10);

  static bool isMonthFirst(Iterable<String> values) {
    var month = false;
    for (final value in values) {
      final m = _slash.firstMatch(value);
      if (m == null) continue;
      if (int.parse(m.group(1)!) > 12) return false;
      month = month || int.parse(m.group(2)!) > 12;
    }
    return month;
  }

  static int guessScale(Iterable<String> values) {
    var max = 0.0;
    for (final value in values) {
      final n = double.tryParse(value);
      if (n != null && n > max) max = n;
    }
    if (max == 0 || max > 10) return 100;
    return max > 5 ? 10 : 5;
  }
}
