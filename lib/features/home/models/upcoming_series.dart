import 'package:mangabaka_app/core/utils/json_utils.dart';
import 'package:mangabaka_app/features/series/models/series_titles.dart';

/// What a work borrows from its series: most upcoming works carry no image, and none a rating.
class UpcomingSeries {
  final String id;
  final String title;
  final String coverUrl;
  final String type;
  final String contentRating;

  /// 1 is the most popular series on the site.
  final int? popularityRank;

  const UpcomingSeries({
    required this.id,
    this.title = '',
    this.coverUrl = '',
    this.type = '',
    this.contentRating = '',
    this.popularityRank,
  });

  factory UpcomingSeries.fromJson(Map<String, dynamic> json) {
    final popularity = json['popularity'];
    final global = popularity is Map ? popularity['global'] : null;
    final rank = global is Map ? JsonUtils.toDouble(global['current']) : null;
    return UpcomingSeries(
      id: json['id']?.toString() ?? '',
      title: SeriesTitles.fromJson(json).main,
      coverUrl: JsonUtils.getCover(json),
      type: json['type']?.toString().toLowerCase() ?? '',
      contentRating: json['content_rating']?.toString().toLowerCase() ?? '',
      popularityRank: rank?.toInt(),
    );
  }
}
