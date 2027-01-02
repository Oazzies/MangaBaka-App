import 'package:mangabaka_app/core/localization/localization_service.dart';

const List<String> filterSeriesTypes = [
  'manga',
  'manhwa',
  'manhua',
  'novel',
  'oel',
];

const List<String> filterPublicationStatuses = [
  'ongoing',
  'releasing',
  'completed',
  'hiatus',
  'cancelled',
];

/// [library] swaps popularity sorts for unread-count ones: the local library lacks popularity.
Map<String, String> searchSortOptions(
  LocalizationService l10n, {
  bool library = false,
}) {
  return {
    if (library) 'updated_at': l10n.translate('recently_updated_sort'),
    'name_asc': l10n.translate('title_asc'),
    'name_desc': l10n.translate('title_desc'),
    if (!library) ...{
      'popularity_asc': l10n.translate('popularity_most_first'),
      'popularity_desc': l10n.translate('popularity_least_first'),
    },
    if (library) ...{
      'my_score_desc': l10n.translate('my_rating_desc'),
      'my_score_asc': l10n.translate('my_rating_asc'),
      'priority_desc': l10n.translate('priority_desc'),
      'priority_asc': l10n.translate('priority_asc'),
    },
    'score_desc': l10n.translate('rating_desc'),
    'score_asc': l10n.translate('rating_asc'),
    'chapters_desc': l10n.translate('chapters_desc'),
    'chapters_asc': l10n.translate('chapters_asc'),
    if (!library) ...{
      'trending_7d': l10n.translate('trending_7d'),
      'trending_30d': l10n.translate('trending_30d'),
    },
    'published_start_date_desc': l10n.translate('published_start_desc'),
    'published_start_date_asc': l10n.translate('published_start_asc'),
    'published_end_date_desc': l10n.translate('published_end_desc'),
    'published_end_date_asc': l10n.translate('published_end_asc'),
    if (library) ...{
      'unread_desc': l10n.translate('unread_desc'),
      'unread_asc': l10n.translate('unread_asc'),
    },
    'random': l10n.translate('random_sort'),
  };
}
