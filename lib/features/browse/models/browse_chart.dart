import 'package:mangabaka_app/core/settings/settings_enums.dart';

enum BrowseChart {
  trending('trending', 'trending_7d'),
  popular('most_popular', 'popularity_asc'),
  topRated('top_rated', 'score_desc'),
  recentlyAdded('recently_added', 'latest'),
  random('random', 'random');

  final String labelKey;
  final String sortBy;

  const BrowseChart(this.labelKey, this.sortBy);
}

extension BrowseFormatApi on BrowseFormat {
  /// The API's own value; null searches every format.
  String? get type => this == BrowseFormat.all ? null : name;

  String get labelKey => switch (this) {
    BrowseFormat.all => 'all',
    BrowseFormat.manga => 'type_manga',
    BrowseFormat.manhwa => 'type_manhwa',
    BrowseFormat.manhua => 'type_manhua',
    BrowseFormat.novel => 'novels',
    BrowseFormat.oel => 'type_oel',
    BrowseFormat.other => 'type_other',
  };
}
