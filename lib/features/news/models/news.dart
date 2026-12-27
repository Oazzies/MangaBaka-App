import 'package:mangabaka_app/features/series/models/series.dart';

enum NewsKind {
  news('default'),
  review('review'),
  releases('releases');

  const NewsKind(this.apiValue);

  final String apiValue;

  static NewsKind parse(Object? raw) =>
      values.firstWhere((kind) => kind.apiValue == raw, orElse: () => news);
}

class News {
  final String id;
  final String title;
  final String url;
  final String author;
  final String source;
  final String publishedAt;
  final NewsKind kind;

  /// The ones the article is about come first, then the ones it only mentions.
  final List<Series> series;

  News({
    required this.id,
    required this.title,
    required this.url,
    required this.author,
    required this.source,
    required this.publishedAt,
    this.kind = NewsKind.news,
    required this.series,
  });

  /// Read as written: the API dates an article at midnight UTC, which is another day further west.
  DateTime? get day {
    final at = DateTime.tryParse(publishedAt);
    return at == null ? null : DateTime(at.year, at.month, at.day);
  }

  News withSeries(List<Series> series) => News(
    id: id,
    title: title,
    url: url,
    author: author,
    source: source,
    publishedAt: publishedAt,
    kind: kind,
    series: series,
  );

  factory News.fromJson(Map<String, dynamic> json) {
    // One malformed linked series must not drop the whole article.
    final seriesList = <Series>[];
    final rawSeries = json['series'];
    if (rawSeries is List) {
      for (final item in rawSeries) {
        if (item is! Map<String, dynamic>) continue;
        try {
          seriesList.add(Series.fromJson(item));
        } on Object {
          continue;
        }
      }
    }

    final about = switch (json['about_series']) {
      final List<dynamic> ids => {for (final id in ids) '$id'},
      _ => const <String>{},
    };

    String sourceName = json['source_name']?.toString() ?? '';

    const sourceNameMap = {
      'ann': 'Anime News Network',
      'mal': 'MyAnimeList',
      'anidb': 'AniDB',
    };

    sourceName = sourceNameMap[sourceName.toLowerCase()] ?? sourceName;

    return News(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      author: json['author']?.toString() ?? '',
      source: sourceName,
      publishedAt: json['published_at']?.toString() ?? '',
      kind: NewsKind.parse(json['type']),
      series: [
        ...seriesList.where((s) => about.contains(s.id)),
        ...seriesList.where((s) => !about.contains(s.id)),
      ],
    );
  }
}
