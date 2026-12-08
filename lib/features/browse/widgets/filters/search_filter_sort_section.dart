import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_dialogs.dart';

class SearchFilterSortSection extends StatelessWidget {
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onFiltersChanged;
  final LocalizationService l10n;
  final Map<String, String> sortOptions;

  /// Offers relevance alone and leaves [filters] untouched, so the stored sort returns afterwards.
  final bool relevanceOnly;

  const SearchFilterSortSection({
    super.key,
    required this.filters,
    required this.onFiltersChanged,
    required this.l10n,
    required this.sortOptions,
    this.relevanceOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final String? subtitle;
    if (relevanceOnly) {
      subtitle = l10n.translate('relevance_sort');
    } else if (filters.sortBy == null) {
      subtitle = l10n.translate('default');
    } else {
      subtitle = sortOptions[filters.sortBy!];
    }
    return SettingsGroup(
      children: [
        SettingsItem(
          icon: Icons.sort_rounded,
          title: l10n.translate('sort_by'),
          subtitle: subtitle,
          isFirst: true,
          isLast: true,
          onTap: () => SearchFilterDialogs.showSortSelectionDialog(
            context: context,
            l10n: l10n,
            sortOptions: relevanceOnly ? const {} : sortOptions,
            defaultLabel: relevanceOnly
                ? l10n.translate('relevance_sort')
                : null,
            currentFilters: relevanceOnly
                ? filters.copyWithSortBy(null)
                : filters,
            onSortSelected: (val) {
              if (relevanceOnly) return;
              onFiltersChanged(filters.copyWith(sortBy: val));
            },
          ),
        ),
      ],
    );
  }
}
