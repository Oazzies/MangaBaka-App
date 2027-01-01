import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';

sealed class DeepLinkTarget {
  const DeepLinkTarget();

  static const _seriesTypeSegments = {
    'manga',
    'manhwa',
    'manhua',
    'novel',
    'oel',
    'other',
  };

  static const _sortedSearches = {
    'popular': 'popularity_asc',
    'highest-rated': 'score_desc',
  };

  static const _webHosts = {'mangabaka.org', 'www.mangabaka.org'};

  /// From the `/v1/series/search` spec: anything else answers 400.
  static const _sortValues = {
    'chapters_asc', 'chapters_desc', 'latest', 'name_asc', 'name_desc',
    'popularity_asc', 'popularity_desc', 'published_end_date_asc',
    'published_end_date_desc', 'published_start_date_asc',
    'published_start_date_desc', 'published_year_asc', 'published_year_desc',
    'random', 'relevance_asc', 'relevance_desc', 'score_asc', 'score_desc',
    'trending_30d', 'trending_7d', 'volumes_asc', 'volumes_desc',
  };
  static const _typeValues = {
    'manga', 'novel', 'manhwa', 'manhua', 'oel', 'other',
  };
  static const _statusValues = {
    'cancelled', 'completed', 'hiatus', 'releasing', 'unknown', 'upcoming',
  };

  /// False for other schemes the app also receives, such as the OAuth redirect.
  static bool isOurs(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'mangabaka') return true;
    return (scheme == 'https' || scheme == 'http') &&
        _webHosts.contains(uri.host.toLowerCase());
  }

  /// Null for a page the app has no screen for and for a link with a broken percent-escape.
  static DeepLinkTarget? parse(Uri uri) {
    if (!isOurs(uri)) return null;
    try {
      return _read(uri);
    } on FormatException {
      return null;
    }
  }

  /// In the custom scheme the host is the first segment: mangabaka://manga/123.
  static DeepLinkTarget? _read(Uri uri) {
    final segments = [
      if (uri.scheme == 'mangabaka' && uri.host.isNotEmpty) uri.host,
      ...uri.pathSegments.where((s) => s.isNotEmpty),
    ];

    if (segments.isEmpty) return const TabTarget(NavTabs.home);

    final first = segments[0].toLowerCase();
    final second = segments.length > 1 ? segments[1] : null;

    // /manga/<id>[/slug] — also the older /series/<id>.
    if (_seriesTypeSegments.contains(first) || first == 'series') {
      if (second != null && _isId(second)) return SeriesTarget(second);
      if (first == 'series' || first == 'other') {
        return const TabTarget(NavTabs.browse);
      }
      return SearchTarget(filters: SearchFilters(type: [first]));
    }

    switch (first) {
      case 'publisher':
        if (second != null && _isId(second)) return PublisherTarget(second);
        return const PublisherListTarget();
      case 'work':
        if (second != null && _isUuid(second)) {
          return WorkTarget(second.toLowerCase());
        }
        return null;
      case 'search':
        return _searchFrom(uri);
      case 'popular':
      case 'highest-rated':
        return SearchTarget(
          filters: SearchFilters(sortBy: _sortedSearches[first]),
        );
      case 'discover':
        return const DiscoverTarget();
      case 'mix':
        return const MixTarget();
      case 'stacks':
        return _parseStacks(second);
      case 'news':
        return const TabTarget(NavTabs.news);
      case 'library':
        return const TabTarget(NavTabs.library);
      case 'profile':
        return const TabTarget(NavTabs.profile);
      case 'my':
        return _parseMy(second);
      case 'u':
        return _parseUser(second, segments.length > 2 ? segments[2] : null);
    }
    return null;
  }

  /// `/u/<username>[/activity|/stacks]`; the site's other user pages fall back to the profile.
  static DeepLinkTarget? _parseUser(String? raw, String? section) {
    final username = raw?.trim() ?? '';
    if (username.isEmpty) return null;
    return switch (section?.toLowerCase()) {
      'activity' => UserActivityTarget(username),
      'stacks' => UserStacksTarget(username),
      _ => UserProfileTarget(username),
    };
  }

  static DeepLinkTarget? _parseMy(String? section) {
    switch (section) {
      case 'library':
        return const TabTarget(NavTabs.library);
      case 'news':
        return const TabTarget(NavTabs.news);
      case 'stats':
        return const StatsTarget();
      case 'discover':
        return const DiscoverTarget();
      case 'stacks':
        return const MyStacksTarget();
      case 'lists':
        return const MyListsTarget();
    }
    return null;
  }

  static DeepLinkTarget _parseStacks(String? section) {
    if (section == null || section.isEmpty) return const StackHubTarget();
    if (section.toLowerCase() == 'new') return const StackListTarget();
    final id = int.tryParse(RegExp(r'^\d+').stringMatch(section) ?? '');
    return id == null ? const StackHubTarget() : StackTarget(id);
  }

  static SearchTarget _searchFrom(Uri uri) {
    final q = uri.queryParametersAll;
    List<String> all(String key, [Set<String>? allowed]) => (q[key] ?? const [])
        .where((v) => v.isNotEmpty && (allowed?.contains(v) ?? true))
        .toList();
    final sort = uri.queryParameters['sort_by'];
    return SearchTarget(
      query: uri.queryParameters['q'] ?? uri.queryParameters['query'] ?? '',
      filters: SearchFilters(
        type: all('type', _typeValues),
        status: all('status', _statusValues),
        genre: all('genre'),
        tag: all('tag'),
        staff: all('staff'),
        publisher: all('publisher'),
        sortBy: _sortValues.contains(sort) ? sort : null,
      ),
    );
  }

  static bool _isId(String s) => RegExp(r'^\d+$').hasMatch(s);

  static bool _isUuid(String s) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(s);
}

class SeriesTarget extends DeepLinkTarget {
  final String id;
  const SeriesTarget(this.id);
}

class PublisherTarget extends DeepLinkTarget {
  final String id;
  const PublisherTarget(this.id);
}

class WorkTarget extends DeepLinkTarget {
  final String id;
  const WorkTarget(this.id);
}

class PublisherListTarget extends DeepLinkTarget {
  const PublisherListTarget();
}

class TabTarget extends DeepLinkTarget {
  final int index;
  const TabTarget(this.index);
}

class SearchTarget extends DeepLinkTarget {
  final String query;
  final SearchFilters filters;
  const SearchTarget({this.query = '', required this.filters});
}

class DiscoverTarget extends DeepLinkTarget {
  const DiscoverTarget();
}

class MixTarget extends DeepLinkTarget {
  const MixTarget();
}

class StatsTarget extends DeepLinkTarget {
  const StatsTarget();
}

class StackHubTarget extends DeepLinkTarget {
  const StackHubTarget();
}

class StackListTarget extends DeepLinkTarget {
  const StackListTarget();
}

class StackTarget extends DeepLinkTarget {
  final int id;
  const StackTarget(this.id);
}

class MyStacksTarget extends DeepLinkTarget {
  const MyStacksTarget();
}

class MyListsTarget extends DeepLinkTarget {
  const MyListsTarget();
}

class UserProfileTarget extends DeepLinkTarget {
  final String username;
  const UserProfileTarget(this.username);
}

class UserActivityTarget extends DeepLinkTarget {
  final String username;
  const UserActivityTarget(this.username);
}

class UserStacksTarget extends DeepLinkTarget {
  final String username;
  const UserStacksTarget(this.username);
}
