import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';

class BrowseResultsHelpers {
  BrowseResultsHelpers._();

  static Map<String, dynamic> buildRequestParams({
    required int page,
    required String? sortBy,
    String? staff,
    String? publisherId,
    String? publisher,
    String? genre,
    String? tag,
    String? excludeUserId,
    double? randomSeed,
  }) {
    final params = <String, dynamic>{
      'limit': AppConstants.defaultPageLimit,
      'page': page,
    };

    if (staff != null) params['staff'] = staff;
    if (publisherId != null) {
      params['publisher_id'] = publisherId;
    } else if (publisher != null) {
      params['publisher'] = publisher;
    }
    if (genre != null) params['genre'] = genre;
    if (tag != null) params['tag'] = tag;
    if (excludeUserId != null && excludeUserId.isNotEmpty) {
      params['exclude_user_library'] = excludeUserId;
    }
    if (sortBy == 'random' && randomSeed != null) {
      params['random_seed'] = randomSeed;
    }

    return params;
  }

  /// Adds a search's filters to a section's own params. A picked type replaces the section's;
  /// genres and tags must match on top of it.
  static Map<String, dynamic> narrow(
    Map<String, dynamic> section,
    SearchFilters filters,
  ) {
    final params = {...section, ...filters.toMap()};
    for (final key in const ['genre', 'tag']) {
      final own = section[key];
      final picked = filters.toMap()[key];
      if (own != null && picked is List) {
        params[key] = {own, ...picked}.toList();
      }
    }
    // The API matches any of several staff or publishers, so a second one would widen the section.
    if (section['staff'] case final own?) params['staff'] = own;
    if (section['publisher'] case final own?) params['publisher'] = own;
    if (section['publisher_id'] != null) params.remove('publisher');
    // "Any of these tags" would let in series from outside the section's own tag.
    if (section['tag'] != null) params.remove('tag_mode');
    return params;
  }

  static String buildTitleText({
    required LocalizationService l10n,
    required String sortType,
    String? staff,
    String? publisher,
    String? titleRefinement,
  }) {
    if (staff != null) {
      return l10n
          .translate('staff_works_title')
          .replaceAll('{name}', l10n.formatPossessive(staff));
    }
    if (publisher != null) {
      final name = l10n.formatPossessive(publisher);
      final refine = titleRefinement;
      if (refine != null && refine.isNotEmpty) {
        return l10n
            .translate('publisher_works_of')
            .replaceAll('{name}', name)
            .replaceAll('{subject}', refine);
      }
      return l10n.translate('staff_works_title').replaceAll('{name}', name);
    }
    return sortType;
  }
}
