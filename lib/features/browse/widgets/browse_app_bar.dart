import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/publisher_sort_sheet.dart';
import 'package:mangabaka_app/features/browse/widgets/search/mb_search_bar.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class BrowseAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isSearching;
  final BrowseController controller;
  final FocusNode searchFocusNode;

  final VoidCallback onEnterSearch;
  final VoidCallback onExitSearch;
  final VoidCallback onScanTap;
  final VoidCallback onSubmit;
  final ValueChanged<AutocompleteSeriesResult> onResultSelected;
  final SeriesPrefetch prefetch;

  /// A full-width field over a centred list looks detached from it.
  static const double _maxSearchWidth = 800;

  const BrowseAppBar({
    super.key,
    required this.isSearching,
    required this.controller,
    required this.searchFocusNode,
    required this.onEnterSearch,
    required this.onExitSearch,
    required this.onScanTap,
    required this.onSubmit,
    required this.onResultSelected,
    required this.prefetch,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return isSearching ? _buildSearching(context) : _buildTitle(context);
  }

  Widget _buildSearching(BuildContext context) {
    return AppBar(
      // The search bar's own back button also clears the query; an implied one would not.
      automaticallyImplyLeading: false,
      centerTitle: true,
      title: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxSearchWidth),
        child: MBSearchBar(
          focusNode: searchFocusNode,
          controller: controller.searchController,
          initialFilters: controller.currentFilters,
          suggestionsAllowed: controller.currentType == BrowseType.series,
          sortsByRelevance: controller.sortsByRelevance,
          onScanTap: onScanTap,
          showFilterButton: controller.currentType != BrowseType.staff,
          onFilterTapOverride: controller.currentType == BrowseType.publishers
              ? () => showPublisherSortSheet(
                  context,
                  current: controller.publisherSort,
                  onSelected: controller.setPublisherSort,
                )
              : null,
          onResultSelected: onResultSelected,
          onChanged: controller.updateSearchQuery,
          prefetch: prefetch,
          onSubmitted: (_) => onSubmit(),
          onFilterApplied: controller.updateFilters,
          onBackTap: onExitSearch,
        ),
      ),
    );
  }

  Widget _buildTitle(BuildContext context) {
    return AppBar(
      centerTitle: true,
      leading: IconButton(
        icon: Icon(Icons.search, color: context.colors.text),
        onPressed: onEnterSearch,
      ),
      title: Text(
        LocalizationService().translate('browse').toUpperCase(),
        style: AppTypography.display(color: context.colors.text, fontSize: 20),
      ),
      actions: [
        const SettingsAppBarButton(),
        const SizedBox(width: 4),
      ],
    );
  }
}

class BrowseResultCount extends StatelessWidget {
  final int total;

  final bool isCapped;

  final String typeLabel;

  const BrowseResultCount({
    super.key,
    required this.total,
    required this.isCapped,
    required this.typeLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 12),
      child: Row(
        children: [
          Icon(
            Icons.article_outlined,
            size: 14,
            color: context.colors.textMuted,
          ),
          const SizedBox(width: 6),
          Text(
            '$total${isCapped ? '+' : ''} $typeLabel',
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
