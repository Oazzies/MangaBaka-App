import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_list.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_series_tile.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';

class ProfileActivityBlock extends StatelessWidget {
  final ActivityFeedBlock block;
  final ProfileBlockOptions options;

  const ProfileActivityBlock({
    super.key,
    required this.block,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final rails = options.rails;
    final title =
        block.title ?? LocalizationService().translate('activity_recent');
    if (block.layout == ActivityFeedLayout.rail) {
      return rails.activityRail(
        context,
        title: title,
        cards: block.shown,
        onViewAll: options.onOpenActivity,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rails.heading(context, title, onViewAll: options.onOpenActivity),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rails.gutter),
          child: ActivityCardList(cards: block.shown),
        ),
      ],
    );
  }
}

class ProfileLibraryRowBlock extends StatelessWidget {
  /// The spec's `sort_by` values; each names a row whose owner gave it no title.
  static const Set<String> _titledSorts = {
    'default',
    'created_at_desc',
    'created_at_asc',
    'updated_at_desc',
    'updated_at_asc',
    'my_rating_desc',
    'my_rating_asc',
    'series_rating_desc',
    'series_rating_asc',
    'start_date_desc',
    'start_date_asc',
    'finish_date_desc',
    'finish_date_asc',
    'priority_desc',
    'priority_asc',
    'published_start_date_desc',
    'published_start_date_asc',
    'trending_7d',
    'trending_30d',
  };

  final LibraryRowBlock block;
  final ProfileBlockOptions options;

  const ProfileLibraryRowBlock({
    super.key,
    required this.block,
    required this.options,
  });

  static String titleFor(LibraryRowBlock block, LocalizationService l10n) =>
      block.title ??
      l10n.translate(
        'profile_row_${_titledSorts.contains(block.sortBy) ? block.sortBy : 'default'}',
      );

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final description = block.description;
    final captioned = block.states.length != 1;
    return options.rails.seriesRow(
      context,
      title: titleFor(block, l10n),
      heroScope: 'profile_${block.id}',
      description: description == null
          ? null
          : Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 13,
              ),
            ),
      items: [
        for (final item in block.shown)
          ProfileSeriesItem(
            series: item.series,
            caption: captioned && item.state != null
                ? l10n.translate(item.state!)
                : null,
          ),
      ],
    );
  }
}

class ProfileTextBlock extends StatelessWidget {
  final TextBlock block;
  final ProfileBlockOptions options;

  const ProfileTextBlock({
    super.key,
    required this.block,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final rails = options.rails;
    final title = block.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) rails.heading(context, title),
        if (block.body.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: rails.gutter),
            child: SeriesNoteMarkdown(
              data: block.body,
              selectable: false,
              imageBuilder: ProfileBioImage.builder,
            ),
          ),
      ],
    );
  }
}
