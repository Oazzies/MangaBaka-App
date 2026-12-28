import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/collections/screens/collections_browse_screen.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_list_item.dart';
import 'package:mangabaka_app/features/staff/models/staff.dart';
import 'package:mangabaka_app/features/staff/widgets/staff_list_item.dart';

class BrowsePeopleResults extends StatelessWidget {
  final List<dynamic> searchResults;
  final BrowseType browseType;
  final Widget? footer;
  final ScrollController scrollController;
  final void Function(String, String, {String? staff}) onNavigateToResults;
  final VoidCallback? onPublisherTap;

  const BrowsePeopleResults({
    super.key,
    required this.searchResults,
    required this.browseType,
    this.footer,
    required this.scrollController,
    required this.onNavigateToResults,
    this.onPublisherTap,
  });

  @override
  Widget build(BuildContext context) {
    final cellHeight = browseType == BrowseType.publishers ? 136.0 : 88.0;
    final footer = this.footer;
    final itemCount = searchResults.length + (footer == null ? 0 : 1);

    Widget buildItem(BuildContext context, int index, EdgeInsetsGeometry? margin) {
      if (browseType == BrowseType.publishers) {
        final publisher = searchResults[index] as Publisher;
        return PublisherListItem(
          publisher: publisher,
          margin: margin,
          onTap: () {
            onPublisherTap?.call();
            PublisherDetailScreen.open(
              context,
              id: publisher.id,
              publisher: publisher,
            );
          },
        );
      }
      final staff = searchResults[index] as Staff;
      return StaffListItem(
        staff: staff,
        margin: margin,
        onTap: () =>
            onNavigateToResults(staff.name, 'popularity_asc', staff: staff.name),
      );
    }

    if (DesktopLayout.isActive(context)) {
      return GridView.builder(
        controller: scrollController,
        padding: const EdgeInsets.symmetric(vertical: 12),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 460,
          mainAxisExtent: cellHeight,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) => index >= searchResults.length
            ? footer!
            : buildItem(context, index, EdgeInsets.zero),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: itemCount,
      itemBuilder: (context, index) => index >= searchResults.length
          ? footer!
          : buildItem(context, index, null),
    );
  }
}

class BrowseEmptyPrompt extends StatelessWidget {
  final BrowseType browseType;
  final LocalizationService l10n;

  const BrowseEmptyPrompt({
    super.key,
    required this.browseType,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    if (browseType == BrowseType.publishers) {
      return Center(
        key: const ValueKey('publishers_prompt'),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BrowsePrompt(type: browseType, text: l10n.translate('no_results')),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.collections_bookmark_rounded, size: 18),
                label: Text(l10n.translate('collections_and_editions')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.colors.accent,
                  side: BorderSide(color: context.colors.border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () => CollectionsBrowseScreen.open(context),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      key: const ValueKey('search_prompt'),
      child: SingleChildScrollView(
        child: BrowsePrompt(
          type: browseType,
          text: l10n.translate('no_results'),
        ),
      ),
    );
  }
}

class BrowsePrompt extends StatelessWidget {
  final BrowseType type;
  final String? text;

  const BrowsePrompt({super.key, required this.type, this.text});

  @override
  Widget build(BuildContext context) {
    final color = context.colors.textMuted;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          switch (type) {
            BrowseType.publishers => Icons.business_rounded,
            BrowseType.staff => Icons.people_rounded,
            _ => Icons.search_rounded,
          },
          size: 64,
          color: color,
        ),
        if (text case final text?) ...[
          const SizedBox(height: 16),
          Text(text, style: AppTypography.sans(color: color, fontSize: 16)),
        ],
      ],
    );
  }
}

class BrowseErrorState extends StatelessWidget {
  final String? error;
  final LocalizationService l10n;
  final VoidCallback? onRetry;

  const BrowseErrorState({
    super.key,
    required this.error,
    required this.l10n,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: context.colors.error,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              error ?? l10n.translate('an_error_occurred'),
              style: AppTypography.sans(color: context.colors.error),
              textAlign: TextAlign.center,
            ),
            if (onRetry case final retry?) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: retry,
                child: Text(l10n.translate('retry')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
