import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_results_controller.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_result_count.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_body.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';

class BrowseResultsView extends StatelessWidget {
  final BrowseResultsController controller;

  /// Shows how much was found, and by which filters.
  final bool showsSummary;
  final MetadataService Function() metadata;
  final ScrollController scrollController;
  final ValueChanged<Series> onSeriesTap;
  final SeriesListDeps deps;

  const BrowseResultsView({
    super.key,
    required this.controller,
    required this.showsSummary,
    required this.metadata,
    required this.scrollController,
    required this.onSeriesTap,
    required this.deps,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Column(
      children: [
        SizedBox(
          height: 2,
          child: controller.isReplacing
              ? LinearProgressIndicator(
                  backgroundColor: Colors.transparent,
                  color: context.colors.accent,
                )
              : null,
        ),
        MbReveal(
          child: showsSummary
              ? FilterChipsRow(
                  filters: controller.filters,
                  onFiltersChanged: controller.setFilters,
                  metadata: metadata(),
                  relevanceOnly: controller.text.isNotEmpty,
                  leading: BrowseResultCount(
                    total: controller.total,
                    isCapped: false,
                    typeLabel: l10n.translate('series'),
                  ),
                )
              : null,
        ),
        Expanded(
          child: BrowseResultsBody(
            error: switch (controller.errorKey) {
              final key? => l10n.translate(key),
              null => null,
            },
            isLoading: controller.isLoading,
            loadMoreFailed: controller.loadMoreFailed,
            onRetryLoadMore: controller.retryLoadMore,
            results: controller.results,
            sortBy: controller.sortBy ?? '',
            scrollController: scrollController,
            onRetry: controller.reload,
            onSeriesTap: onSeriesTap,
            deps: deps,
          ),
        ),
      ],
    );
  }
}
