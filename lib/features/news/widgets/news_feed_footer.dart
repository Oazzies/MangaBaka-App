import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';

String newsEmptyMessage(NewsFeedController feed) =>
    LocalizationService().translate(
      feed.errorKey ??
          (!feed.onlyLibrary
              ? 'no_results'
              : feed.libraryIsEmpty
              ? 'empty_library'
              : 'news_none_in_library'),
    );

/// Loading, retrying, or going further back for news about the library.
class NewsFeedFooter extends StatelessWidget {
  final NewsFeedController feed;

  const NewsFeedFooter({super.key, required this.feed});

  @override
  Widget build(BuildContext context) => feed.canLookFurther
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: MbPill(
              label: LocalizationService().translate('news_show_older'),
              icon: Icons.expand_more_rounded,
              onTap: feed.loadMore,
            ),
          ),
        )
      : LoadMoreFooter(
          loading: feed.loadingMore && !feed.pending,
          failed: feed.loadMoreFailed,
          onRetry: feed.retryLoadMore,
        );
}
