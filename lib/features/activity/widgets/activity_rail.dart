import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_tile.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_text.dart';

/// A cover with what changed under it. Fills a [width] by [heightFor] slot.
class ActivityRailTile extends StatelessWidget {
  final ActivityCard card;

  const ActivityRailTile({super.key, required this.card});

  static const double _titleSize = 13;
  static const double _bodySize = 12;

  static double textHeight(BuildContext context) {
    final s = MediaQuery.textScalerOf(context);
    return 6 + s.scale(_titleSize) * 1.25 + s.scale(_bodySize) * 1.3 * 2 + 2;
  }

  static double heightFor(BuildContext context, double width) =>
      width * 1.5 + textHeight(context);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final card = this.card;
    final title = switch (card) {
      final ActivitySeriesCard s => s.series.getDisplayTitle(
        SettingsManager().defaultTitleLanguage,
      ),
      final ActivityBulkCard b => ActivityText.bulk(b, l10n),
    };
    final summary = switch (card) {
      final ActivitySeriesCard s =>
        ActivityText.changes(s, l10n).firstOrNull ??
            ActivityText.updates(s.updateCount, l10n),
      ActivityBulkCard() => '',
    };
    final when = ActivityText.when(context, card.endedAt ?? card.startedAt);
    TextStyle body(Color color) =>
        AppTypography.sans(color: color, fontSize: _bodySize, height: 1.3);

    final tile = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 2 / 3,
          child: switch (card) {
            final ActivitySeriesCard s => MbCover(
              url: s.series.coverUrl,
              width: double.infinity,
              height: double.infinity,
              radius: 12,
              blurred: WidgetUtils.isRatingBlurred(s.series.contentRating),
              memCacheWidth: 240,
            ),
            final ActivityBulkCard b => ActivityBulkMark(
              action: b.action,
              width: double.infinity,
              height: double.infinity,
              iconSize: 40,
            ),
          },
        ),
        const SizedBox(height: 6),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.sans(
            color: c.text,
            fontSize: _titleSize,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        Text(
          summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: body(c.text),
        ),
        Text(
          when,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: body(c.textMuted),
        ),
      ],
    );
    if (card is! ActivitySeriesCard) return tile;
    return MbTappable(
      onTap: () => ActivityCardTile.openSeries(context, card.series),
      child: tile,
    );
  }
}

/// Previous cards stay up while a reload runs; the slot keeps its height in every state.
class ActivityRail extends StatelessWidget {
  final String title;
  final List<ActivityCard> cards;
  final bool loading;
  final Object? error;
  final VoidCallback? onRetry;
  final VoidCallback? onViewAll;
  final double gutter;
  final double tileWidth;

  const ActivityRail({
    super.key,
    required this.title,
    required this.cards,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onViewAll,
    this.gutter = AppConstants.horizontalPadding,
    this.tileWidth = 120,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final height = ActivityRailTile.heightFor(context, tileWidth);
    final Widget body;
    if (cards.isNotEmpty) {
      body = ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SizedBox(
          width: tileWidth,
          child: MbEntrance(
            index: i,
            child: ActivityRailTile(card: cards[i]),
          ),
        ),
      );
    } else if (loading) {
      body = ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: gutter),
        itemCount: 6,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => Align(
          alignment: Alignment.topCenter,
          child: Container(
            width: tileWidth,
            height: tileWidth * 1.5,
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      );
    } else {
      final failed = error != null;
      body = Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                failed
                    ? ErrorMessages.describe(error!, l10n)
                    : l10n.translate('activity_empty'),
                textAlign: TextAlign.center,
                style: AppTypography.sans(color: c.textMuted, fontSize: 14),
              ),
              if (failed && onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: Text(l10n.translate('retry')),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MbSectionHeader(
          title: title,
          onAction: onViewAll,
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
        ),
        SizedBox(height: height, child: body),
      ],
    );
  }
}
