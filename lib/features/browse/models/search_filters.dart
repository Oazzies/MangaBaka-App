import 'package:mangabaka_app/features/browse/models/series_languages.dart';

class SearchFilters {
  final List<String> type;
  final List<String> typeNot;
  final List<String> status;
  final List<String> statusNot;
  final List<String> genre;
  final List<String> genreNot;
  final List<String> tag;
  final List<String> tagNot;
  final List<String> staff;
  final List<String> publisher;

  /// Narrows within what the user's content preference already allows.
  final List<String> contentRating;
  final List<String> contentRatingNot;

  /// Values from [SeriesLanguages], which [toMap] turns into API codes.
  final List<String> originalLanguage;
  final List<String> originalLanguageNot;
  final List<String> availableLanguage;
  final List<String> availableLanguageNot;
  final String? sortBy;
  final double ratingLower;
  final double ratingUpper;
  final int? publishedYearLower;
  final int? publishedYearUpper;
  final bool? isLicensed;

  final bool? hasAnime;
  final String tagMode;

  bool get isEmpty =>
      type.isEmpty &&
      typeNot.isEmpty &&
      status.isEmpty &&
      statusNot.isEmpty &&
      genre.isEmpty &&
      genreNot.isEmpty &&
      tag.isEmpty &&
      tagNot.isEmpty &&
      staff.isEmpty &&
      publisher.isEmpty &&
      contentRating.isEmpty &&
      contentRatingNot.isEmpty &&
      originalLanguage.isEmpty &&
      originalLanguageNot.isEmpty &&
      availableLanguage.isEmpty &&
      availableLanguageNot.isEmpty &&
      sortBy == null &&
      ratingLower == 0 &&
      ratingUpper == 100 &&
      publishedYearLower == null &&
      publishedYearUpper == null &&
      isLicensed == null &&
      hasAnime == null &&
      tagMode == 'and';

  int get activeFiltersCount {
    int count = 0;
    count += type.length;
    count += typeNot.length;
    count += status.length;
    count += statusNot.length;
    count += genre.length;
    count += genreNot.length;
    count += tag.length;
    count += tagNot.length;
    count += staff.length;
    count += publisher.length;
    count += contentRating.length;
    count += contentRatingNot.length;
    count += originalLanguage.length;
    count += originalLanguageNot.length;
    count += availableLanguage.length;
    count += availableLanguageNot.length;
    if (sortBy != null && sortBy!.isNotEmpty) count++;
    if (ratingLower > 0 || ratingUpper < 100) count++;
    if (publishedYearLower != null || publishedYearUpper != null) count++;
    if (isLicensed != null) count++;
    if (hasAnime != null) count++;
    if (tagMode != 'and') count++;
    return count;
  }

  SearchFilters({
    this.type = const [],
    this.typeNot = const [],
    this.status = const [],
    this.statusNot = const [],
    this.genre = const [],
    this.genreNot = const [],
    this.tag = const [],
    this.tagNot = const [],
    this.staff = const [],
    this.publisher = const [],
    this.contentRating = const [],
    this.contentRatingNot = const [],
    this.originalLanguage = const [],
    this.originalLanguageNot = const [],
    this.availableLanguage = const [],
    this.availableLanguageNot = const [],
    this.sortBy,
    this.ratingLower = 0,
    this.ratingUpper = 100,
    this.publishedYearLower,
    this.publishedYearUpper,
    this.isLicensed,
    this.hasAnime,
    this.tagMode = 'and',
  });

  SearchFilters copyWith({
    List<String>? type,
    List<String>? typeNot,
    List<String>? status,
    List<String>? statusNot,
    List<String>? genre,
    List<String>? genreNot,
    List<String>? tag,
    List<String>? tagNot,
    List<String>? staff,
    List<String>? publisher,
    List<String>? contentRating,
    List<String>? contentRatingNot,
    List<String>? originalLanguage,
    List<String>? originalLanguageNot,
    List<String>? availableLanguage,
    List<String>? availableLanguageNot,
    String? sortBy,
    double? ratingLower,
    double? ratingUpper,
    int? publishedYearLower,
    int? publishedYearUpper,
    bool? isLicensed,
    bool? hasAnime,
    String? tagMode,
  }) {
    return SearchFilters(
      type: type ?? this.type,
      typeNot: typeNot ?? this.typeNot,
      status: status ?? this.status,
      statusNot: statusNot ?? this.statusNot,
      genre: genre ?? this.genre,
      genreNot: genreNot ?? this.genreNot,
      tag: tag ?? this.tag,
      tagNot: tagNot ?? this.tagNot,
      staff: staff ?? this.staff,
      publisher: publisher ?? this.publisher,
      contentRating: contentRating ?? this.contentRating,
      contentRatingNot: contentRatingNot ?? this.contentRatingNot,
      originalLanguage: originalLanguage ?? this.originalLanguage,
      originalLanguageNot: originalLanguageNot ?? this.originalLanguageNot,
      availableLanguage: availableLanguage ?? this.availableLanguage,
      availableLanguageNot: availableLanguageNot ?? this.availableLanguageNot,
      sortBy: sortBy ?? this.sortBy,
      ratingLower: ratingLower ?? this.ratingLower,
      ratingUpper: ratingUpper ?? this.ratingUpper,
      publishedYearLower: publishedYearLower ?? this.publishedYearLower,
      publishedYearUpper: publishedYearUpper ?? this.publishedYearUpper,
      isLicensed: isLicensed != null
          ? (isLicensed ? true : (this.isLicensed == false ? false : null))
          : this.isLicensed,
      hasAnime: hasAnime ?? this.hasAnime,
      tagMode: tagMode ?? this.tagMode,
    );
  }

  SearchFilters copyWithSortBy(String? sortBy) => _replace(sortBy: () => sortBy);

  SearchFilters copyWithYear({
    int? publishedYearLower,
    int? publishedYearUpper,
  }) => _replace(
    publishedYearLower: () => publishedYearLower,
    publishedYearUpper: () => publishedYearUpper,
  );

  SearchFilters copyWithIsLicensed(bool? isLicensed) =>
      _replace(isLicensed: () => isLicensed);

  SearchFilters copyWithHasAnime(bool? hasAnime) =>
      _replace(hasAnime: () => hasAnime);

  /// For the fields [copyWith] cannot set back to null.
  SearchFilters _replace({
    String? Function()? sortBy,
    int? Function()? publishedYearLower,
    int? Function()? publishedYearUpper,
    bool? Function()? isLicensed,
    bool? Function()? hasAnime,
  }) => SearchFilters(
    type: type,
    typeNot: typeNot,
    status: status,
    statusNot: statusNot,
    genre: genre,
    genreNot: genreNot,
    tag: tag,
    tagNot: tagNot,
    staff: staff,
    publisher: publisher,
    contentRating: contentRating,
    contentRatingNot: contentRatingNot,
    originalLanguage: originalLanguage,
    originalLanguageNot: originalLanguageNot,
    availableLanguage: availableLanguage,
    availableLanguageNot: availableLanguageNot,
    sortBy: sortBy == null ? this.sortBy : sortBy(),
    ratingLower: ratingLower,
    ratingUpper: ratingUpper,
    publishedYearLower: publishedYearLower == null
        ? this.publishedYearLower
        : publishedYearLower(),
    publishedYearUpper: publishedYearUpper == null
        ? this.publishedYearUpper
        : publishedYearUpper(),
    isLicensed: isLicensed == null ? this.isLicensed : isLicensed(),
    hasAnime: hasAnime == null ? this.hasAnime : hasAnime(),
    tagMode: tagMode,
  );

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{};

    if (type.isNotEmpty) map['type'] = type;
    if (typeNot.isNotEmpty) map['type_not'] = typeNot;
    if (status.isNotEmpty) map['status'] = status;
    if (statusNot.isNotEmpty) map['status_not'] = statusNot;
    if (genre.isNotEmpty) map['genre'] = genre;
    if (genreNot.isNotEmpty) map['genre_not'] = genreNot;
    if (tag.isNotEmpty) map['tag'] = tag;
    if (tagNot.isNotEmpty) map['tag_not'] = tagNot;
    if (staff.isNotEmpty) map['staff'] = staff;
    if (publisher.isNotEmpty) map['publisher'] = publisher;
    if (contentRating.isNotEmpty) map['content_rating'] = contentRating;
    if (contentRatingNot.isNotEmpty) {
      map['not_content_rating'] = contentRatingNot;
    }
    for (final (key, languages) in [
      ('original_language', originalLanguage),
      ('original_language_not', originalLanguageNot),
      ('available_language', availableLanguage),
      ('available_language_not', availableLanguageNot),
    ]) {
      if (languages.isNotEmpty) map[key] = SeriesLanguages.toApi(languages);
    }

    if (sortBy != null && sortBy!.isNotEmpty) {
      map['sort_by'] = sortBy;
      // Excludes unrated series when sorting by community rating.
      if (sortBy!.startsWith('score_') && ratingLower == 0) {
        map['rating_lower'] = 1;
      }
    }
    if (ratingLower > 0) map['rating_lower'] = ratingLower.toInt();
    if (ratingUpper < 100) map['rating_upper'] = ratingUpper.toInt();

    if (publishedYearLower != null) {
      map['published_start_date_lower'] = publishedYearLower.toString();
    }
    if (publishedYearUpper != null) {
      map['published_start_date_upper'] = publishedYearUpper.toString();
    }

    if (isLicensed != null) map['is_licensed'] = isLicensed;
    if (hasAnime != null) map['has_anime'] = hasAnime;
    if (tagMode != 'and') map['tag_mode'] = tagMode;

    return map;
  }
}
