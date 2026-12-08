import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/utils/json_utils.dart';
import 'package:mangabaka_app/features/series/models/series_titles.dart';

class AutocompleteSeriesResult {
  final int id;
  final String title;
  final String thumbnailUrl;
  final String type;
  final int? year;
  final List<String> genres;
  final List<String> allTitles;

  const AutocompleteSeriesResult({
    required this.id,
    required this.title,
    required this.thumbnailUrl,
    this.type = '',
    this.year,
    this.genres = const [],
    this.allTitles = const [],
  });

  factory AutocompleteSeriesResult.fromJson(
    Map<String, dynamic> json, {
    TitleLanguage preference = TitleLanguage.defaultLang,
  }) {
    final titles = SeriesTitles.fromJson(json);
    final shown = titles.display(preference);
    final displayTitle = shown.isNotEmpty
        ? shown
        : LocalizationService().translate('unknown_title');
    final allTitlesList = [
      shown,
      titles.main,
      titles.native,
      titles.romanized,
      ...titles.secondary,
    ];
    final thumbnail = JsonUtils.getCover(json);

    final genresList = <String>[];
    final genres = json['genres'];
    if (genres is List) {
      for (final g in genres.take(3)) {
        if (g is String) genresList.add(g);
      }
    }

    int? year;
    final published = json['published'];
    if (published is Map) {
      final startDate = published['start_date']?.toString() ?? '';
      if (startDate.length >= 4) {
        year = int.tryParse(startDate.substring(0, 4));
      }
    }
    year ??= json['year'] is int ? json['year'] as int : null;

    return AutocompleteSeriesResult(
      id: (json['id'] is int)
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: displayTitle,
      thumbnailUrl: thumbnail,
      type: json['type']?.toString() ?? '',
      year: year,
      genres: genresList,
      allTitles: allTitlesList
          .where((t) => t.isNotEmpty)
          .toSet()
          .toList(),
    );
  }

  factory AutocompleteSeriesResult.fromLibraryData({
    required int id,
    required String title,
    required String thumbnailUrl,
    String type = '',
    int? year,
    List<String> genres = const [],
    List<String> allTitles = const [],
  }) {
    return AutocompleteSeriesResult(
      id: id,
      title: title,
      thumbnailUrl: thumbnailUrl,
      type: type,
      year: year,
      genres: genres,
      allTitles: allTitles,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AutocompleteSeriesResult &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'AutocompleteSeriesResult(id: $id, title: $title)';
}
