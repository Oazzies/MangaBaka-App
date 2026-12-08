import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_list.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_status_widgets.dart';

class BrowseResultsBody extends StatelessWidget {
  final String? error;
  final bool isLoading;
  final bool loadMoreFailed;
  final VoidCallback? onRetryLoadMore;
  final List<Series> results;
  final String sortBy;
  final ScrollController scrollController;
  final VoidCallback onRetry;
  final Function(Series) onSeriesTap;
  final String? heroTagPrefix;
  final SeriesListDeps deps;

  const BrowseResultsBody({
    required this.error,
    required this.isLoading,
    this.loadMoreFailed = false,
    this.onRetryLoadMore,
    required this.results,
    required this.sortBy,
    required this.scrollController,
    required this.onRetry,
    required this.onSeriesTap,
    required this.deps,
    this.heroTagPrefix,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (error != null && results.isEmpty) {
      return BrowseResultsError(error: error!, onRetry: onRetry);
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.topCenter,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        );
      },
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: results.isEmpty && isLoading
          ? const BrowseResultsLoading()
          : results.isEmpty
          ? const BrowseResultsEmpty()
          : BrowseResultsList(
              results: results,
              scrollController: scrollController,
              isLoading: isLoading,
              loadMoreFailed: loadMoreFailed,
              onRetryLoadMore: onRetryLoadMore,
              shouldShowRanking: sortBy == 'popularity_asc',
              onSeriesTap: onSeriesTap,
              heroTagPrefix: heroTagPrefix,
              deps: deps,
            ),
    );
  }
}
