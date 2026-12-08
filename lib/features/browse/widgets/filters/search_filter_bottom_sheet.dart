import 'package:mangabaka_app/core/widgets/design/mb_badge.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/browse/controllers/search_filter_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';

import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_details_section.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_categories_section.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_type_status_section.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_sort_section.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';

class SearchFilterBottomSheet extends StatefulWidget {
  final SearchFilters initialFilters;
  final ValueChanged<SearchFilters> onApply;
  final bool showLibrarySorts;
  final bool relevanceOnly;

  const SearchFilterBottomSheet({
    super.key,
    required this.initialFilters,
    required this.onApply,
    this.showLibrarySorts = false,
    this.relevanceOnly = false,
  });

  @override
  State<SearchFilterBottomSheet> createState() =>
      _SearchFilterBottomSheetState();
}

class _SearchFilterBottomSheetState extends State<SearchFilterBottomSheet> {
  late SearchFilters _filters;

  final List<String> _types = filterSeriesTypes;
  final List<String> _statuses = filterPublicationStatuses;

  Map<String, String> _getSortOptions(LocalizationService l10n) =>
      searchSortOptions(l10n, library: widget.showLibrarySorts);

  late final SearchFilterController _vocab;

  @override
  void initState() {
    super.initState();
    _filters = widget.initialFilters;
    _vocab = SearchFilterController(searchService: getIt<SeriesSearchService>())
      ..loadMetadata();
  }

  @override
  void dispose() {
    _vocab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService(),
      builder: (context, _) {
        final l10n = LocalizationService();
        final sortOptions = _getSortOptions(l10n);
        // Relevance is then the only sort, so the stored one is not an active filter.
        final activeCount = widget.relevanceOnly
            ? _filters.copyWithSortBy(null).activeFiltersCount
            : _filters.activeFiltersCount;
        final isDialog = prefersDialogSheet(context);

        return Container(
          height: isDialog ? null : MediaQuery.sizeOf(context).height * 0.9,
          decoration: BoxDecoration(
            color: isDialog
                ? context.colors.surface
                : context.colors.background,
            borderRadius: isDialog
                ? BorderRadius.circular(24)
                : const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AdaptiveSheetHandle(width: 40, topSpacing: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () =>
                          setState(() => _filters = SearchFilters()),
                      style: TextButton.styleFrom(
                        foregroundColor: context.colors.textMuted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                      child: Text(l10n.translate('reset').toUpperCase()),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.translate('filters').toUpperCase(),
                          style: AppTypography.display(
                            color: context.colors.text,
                            fontSize: 18,
                          ),
                        ),
                        // Countable state takes the accent everywhere in the design system.
                        if (activeCount > 0) ...[
                          const SizedBox(width: 8),
                          MbBadge.accent(label: '$activeCount'),
                        ],
                      ],
                    ),
                    MbTappable(
                      pressedScale: 0.95,
                      onTap: () {
                        widget.onApply(_filters);
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.accent,
                          borderRadius: BorderRadius.circular(
                            AppConstants.pillRadius,
                          ),
                        ),
                        child: Text(
                          l10n.translate('apply').toUpperCase(),
                          style: AppTypography.display(
                            color: context.colors.onAccent,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListenableBuilder(
                  listenable: _vocab,
                  builder: (context, _) => _vocab.isLoadingMetadata
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: MbSpinner()),
                        )
                      : ListView(
                          shrinkWrap: isDialog,
                          padding: EdgeInsets.only(
                            left: AppConstants.horizontalPadding,
                            right: AppConstants.horizontalPadding,
                            top: 8,
                            bottom: 40,
                          ),
                          children: [
                            SearchFilterSortSection(
                              filters: _filters,
                              onFiltersChanged: (newFilters) =>
                                  setState(() => _filters = newFilters),
                              l10n: l10n,
                              sortOptions: sortOptions,
                              relevanceOnly: widget.relevanceOnly,
                            ),
                            const SizedBox(height: 8),
                            SearchFilterCategoriesSection(
                              filters: _filters,
                              onFiltersChanged: (newFilters) =>
                                  setState(() => _filters = newFilters),
                              l10n: l10n,
                              genres: _vocab.genres,
                              tags: _vocab.tags,
                            ),
                            const SizedBox(height: 8),
                            SearchFilterTypeStatusSection(
                              filters: _filters,
                              onFiltersChanged: (newFilters) =>
                                  setState(() => _filters = newFilters),
                              l10n: l10n,
                              types: _types,
                              statuses: _statuses,
                            ),
                            const SizedBox(height: 8),
                            SearchFilterDetailsSection(
                              filters: _filters,
                              onFiltersChanged: (newFilters) =>
                                  setState(() => _filters = newFilters),
                              l10n: l10n,
                            ),
                            const SizedBox(height: 32),
                          ],
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
