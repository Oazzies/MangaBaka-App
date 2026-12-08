import 'package:mangabaka_app/core/utils/json_utils.dart';

class StatBucket {
  final String key;
  final int count;

  const StatBucket({required this.key, required this.count});
}

class StatTag {
  final String id;
  final String name;
  final int count;
  final double share;
  final double catalogShare;

  const StatTag({
    required this.id,
    required this.name,
    required this.count,
    required this.share,
    required this.catalogShare,
  });

  double get lift => catalogShare > 0 ? share / catalogShare : 0;
}

class SharedPublisher {
  final String id;
  final String name;
  final int sharedCount;

  const SharedPublisher({
    required this.id,
    required this.name,
    required this.sharedCount,
  });
}

class PublisherStats {
  final int seriesCount;
  final int taggedCount;
  final int hasAnime;
  final double? averageScore;
  final int? firstYear;
  final int? lastYear;
  final List<StatBucket> mediaTypes;
  final List<StatBucket> statuses;
  final List<StatBucket> contentRatings;
  final List<StatBucket> decades;
  final List<StatTag> knownFor;
  final List<StatTag> genres;
  final List<StatTag> audience;
  final List<SharedPublisher> sharesWith;

  const PublisherStats({
    this.seriesCount = 0,
    this.taggedCount = 0,
    this.hasAnime = 0,
    this.averageScore,
    this.firstYear,
    this.lastYear,
    this.mediaTypes = const [],
    this.statuses = const [],
    this.contentRatings = const [],
    this.decades = const [],
    this.knownFor = const [],
    this.genres = const [],
    this.audience = const [],
    this.sharesWith = const [],
  });

  static List<StatBucket> _buckets(Object? raw, String keyField) => [
    if (raw is List)
      for (final e in raw)
        if (e is Map)
          StatBucket(
            key: e[keyField]?.toString() ?? '',
            count: JsonUtils.toDouble(e['count'])?.toInt() ?? 0,
          ),
  ];

  static List<StatTag> _tags(Object? raw) => [
    if (raw is List)
      for (final e in raw)
        if (e is Map)
          StatTag(
            id: e['id']?.toString() ?? '',
            name: e['name']?.toString() ?? '',
            count: JsonUtils.toDouble(e['count'])?.toInt() ?? 0,
            share: JsonUtils.toDouble(e['share']) ?? 0,
            catalogShare: JsonUtils.toDouble(e['catalog_share']) ?? 0,
          ),
  ];

  factory PublisherStats.fromJson(Map<String, dynamic> json) {
    final years = json['years'];
    final score = json['score'];
    final shares = json['shares_with'];
    return PublisherStats(
      seriesCount: JsonUtils.toDouble(json['series_count'])?.toInt() ?? 0,
      taggedCount: JsonUtils.toDouble(json['tagged_count'])?.toInt() ?? 0,
      hasAnime: JsonUtils.toDouble(json['has_anime'])?.toInt() ?? 0,
      averageScore: score is Map
          ? JsonUtils.toDouble(score['average'])
          : null,
      firstYear: years is Map ? JsonUtils.toDouble(years['first'])?.toInt() : null,
      lastYear: years is Map ? JsonUtils.toDouble(years['last'])?.toInt() : null,
      mediaTypes: _buckets(json['media_type'], 'key'),
      statuses: _buckets(json['status'], 'key'),
      contentRatings: _buckets(json['content_rating'], 'key'),
      decades: _buckets(json['decades'], 'decade'),
      knownFor: _tags(json['known_for']),
      genres: _tags(json['genres']),
      audience: _tags(json['audience']),
      sharesWith: [
        if (shares is List)
          for (final e in shares)
            if (e is Map)
              SharedPublisher(
                id: e['id']?.toString() ?? '',
                name: e['name']?.toString() ?? '',
                sharedCount: JsonUtils.toDouble(e['shared_count'])?.toInt() ?? 0,
              ),
      ],
    );
  }
}
