import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/widgets/news_columns_sliver.dart';
import 'package:mangabaka_app/features/news/widgets/news_list_item.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';

/// One or two lazy columns, with the load-more footer after them.
class NewsFeed extends StatelessWidget {
  final ScrollController scrollController;
  final List<News> newsList;
  final int columns;
  final bool loadingMore;
  final bool loadMoreFailed;
  final VoidCallback onRetryLoadMore;
  final SeriesPrefetch prefetch;

  const NewsFeed({
    super.key,
    required this.scrollController,
    required this.newsList,
    required this.columns,
    required this.loadingMore,
    required this.loadMoreFailed,
    required this.onRetryLoadMore,
    required this.prefetch,
  });

  @override
  Widget build(BuildContext context) {
    final grid = columns > 1;
    return CustomScrollView(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: grid
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
              : EdgeInsets.zero,
          sliver: NewsColumnsSliver(
            itemCount: newsList.length,
            columns: columns,
            gap: 12,
            itemBuilder: (context, index) {
              final item = NewsListItem(
                key: ValueKey('news_${newsList[index].id}'),
                news: newsList[index],
                prefetch: prefetch,
              );
              return grid ? item : MbEntrance(index: index, child: item);
            },
          ),
        ),
        SliverToBoxAdapter(
          child: LoadMoreFooter(
            loading: loadingMore,
            failed: loadMoreFailed,
            onRetry: onRetryLoadMore,
          ),
        ),
      ],
    );
  }
}

/// Inside the refresh indicator, so an empty or failed feed can still be pulled.
class NewsEmptyState extends StatelessWidget {
  final LocalizationService l10n;
  final String? errorKey;
  final VoidCallback onRetry;

  const NewsEmptyState({
    super.key,
    required this.l10n,
    required this.errorKey,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.translate(errorKey ?? 'no_results'),
                    textAlign: TextAlign.center,
                    style: AppTypography.sans(color: context.colors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  MbSecondaryButton(
                    label: l10n.translate(errorKey == null ? 'refresh' : 'retry'),
                    icon: Icons.refresh_rounded,
                    expand: false,
                    onPressed: onRetry,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class NewsBackToTopFab extends StatelessWidget {
  final LocalizationService l10n;
  final ScrollController scrollController;

  const NewsBackToTopFab({
    super.key,
    required this.l10n,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return WidgetUtils.tooltip(
      message: l10n.translate('back_to_top'),
      child: FloatingActionButton(
        onPressed: () {
          scrollController.animateTo(
            0,
            duration: AppConstants.mediumAnimationDuration,
            curve: Curves.easeInOut,
          );
        },
        backgroundColor: context.colors.accent,
        child: Icon(Icons.arrow_upward, color: context.colors.background),
      ),
    );
  }
}
