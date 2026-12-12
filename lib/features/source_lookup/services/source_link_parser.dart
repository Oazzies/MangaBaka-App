import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';

abstract final class SourceLinkParser {
  static final _whitespace = RegExp(r'\s');
  static final _urlInText = RegExp(
    r'(?:https?|mangabaka)://\S+',
    caseSensitive: false,
  );
  static final _trailingPunctuation = RegExp('[.,;:!?)\\]>}"\'…]+\$');
  static final _numeric = RegExp(r'^\d+$');
  static final _base36 = RegExp(r'^[0-9a-z]{1,12}$');
  static final _slug = RegExp(r'^[0-9a-z_-]+$');

  /// Anime-Planet listing pages that sit where a series slug would.
  static const _animePlanetPages = {
    'all',
    'characters',
    'magazines',
    'read-online',
    'recommendations',
    'tags',
    'top-manga',
  };

  /// The API's path ids are 32-bit signed integers.
  static const _maxIntId = 2147483647;

  /// The whole query must be one link; a scheme is optional, as in a pasted address bar.
  static SourceLink? parse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.contains(_whitespace)) return null;
    final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    return uri == null ? null : fromUri(uri);
  }

  static List<Uri> urlsIn(String text) => [
    for (final match in _urlInText.allMatches(text))
      ?Uri.tryParse(match.group(0)!.replaceFirst(_trailingPunctuation, '')),
  ];

  /// Null for a malformed percent-escape too: `pathSegments` throws on one.
  static SourceLink? fromUri(Uri uri) {
    try {
      return _fromUri(uri);
    } on FormatException {
      return null;
    }
  }

  static SourceLink? _fromUri(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return null;
    if (uri.userInfo.isNotEmpty) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final first = segments.first.toLowerCase();
    final second = segments.length > 1 ? segments[1].toLowerCase() : null;

    switch (_siteHost(uri.host)) {
      case 'anilist.co':
        return first == 'manga' ? _intLink(SeriesSource.anilist, second) : null;
      case 'myanimelist.net':
        if (first == 'manga.php') {
          return _intLink(SeriesSource.myAnimeList, uri.queryParameters['id']);
        }
        return first == 'manga'
            ? _intLink(SeriesSource.myAnimeList, second)
            : null;
      case 'mangaupdates.com':
        return _mangaUpdates(uri, first, second);
      case 'kitsu.app' || 'kitsu.io':
        return first == 'manga' ? _slugLink(SeriesSource.kitsu, second) : null;
      case 'anime-planet.com':
        if (first != 'manga' || _animePlanetPages.contains(second)) return null;
        return _slugLink(SeriesSource.animePlanet, second);
    }
    return null;
  }

  static String _siteHost(String host) {
    final lower = host.toLowerCase();
    for (final prefix in const ['www.', 'm.']) {
      if (lower.startsWith(prefix)) return lower.substring(prefix.length);
    }
    return lower;
  }

  static SourceLink? _mangaUpdates(Uri uri, String first, String? second) {
    if (first == 'series.html') {
      final link = _intLink(
        SeriesSource.mangaUpdates,
        uri.queryParameters['id'],
      );
      return link == null
          ? null
          : SourceLink(SeriesSource.mangaUpdates, link.id, legacyId: true);
    }
    if (first != 'series' || second == null) return null;
    return _base36.hasMatch(second)
        ? SourceLink(SeriesSource.mangaUpdates, second)
        : null;
  }

  static SourceLink? _intLink(SeriesSource source, String? raw) {
    if (raw == null || !_numeric.hasMatch(raw)) return null;
    final id = int.tryParse(raw);
    if (id == null || id <= 0 || id > _maxIntId) return null;
    return SourceLink(source, id.toString());
  }

  static SourceLink? _slugLink(SeriesSource source, String? raw) {
    if (raw == null || !_slug.hasMatch(raw)) return null;
    if (_numeric.hasMatch(raw)) return _intLink(source, raw);
    return SourceLink(source, raw);
  }
}
