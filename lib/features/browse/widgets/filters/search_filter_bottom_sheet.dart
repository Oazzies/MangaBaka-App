import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/browse/controllers/search_filter_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';

import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_sheet_header.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_details_section.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_categories_section.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/search_filter_language_section.dart';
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

  /// False in a list that is already of one publisher.
  final bool showPublisher;

  /// The library never shows them: it stores no languages to filter on.
  final bool showLanguages;

  const SearchFilterBottomSheet({
    super.key,
    required this.initialFilters,
    required this.onApply,
    this.showLibrarySorts = false,
    this.relevanceOnly = false,
    this.showPublisher = true,
    this.showLanguages = true,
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
              FilterSheetHeader(
                activeCount: activeCount,
                onReset: () => setState(() => _filters = SearchFilters()),
                onApply: () {
                  widget.onApply(_filters);
                  Navigator.pop(context);
                },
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
                              showPublisher: widget.showPublisher,
                            ),
                            const SizedBox(height: 8),
                            if (widget.showLanguages &&
                                !widget.showLibrarySorts) ...[
                              SearchFilterLanguageSection(
                                filters: _filters,
                                onFiltersChanged: (newFilters) =>
                                    setState(() => _filters = newFilters),
                                l10n: l10n,
                              ),
                              const SizedBox(height: 8),
                            ],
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
