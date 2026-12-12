import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_text.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// One card of a feed: a series session or an import's count. Fills a [heightFor] slot.
class ActivityCardTile extends StatelessWidget {
  final ActivityCard card;

  const ActivityCardTile({super.key, required this.card});

  /// Wider than this a feed adds a column.
  static const double maxWidth = 560;

  static const double _pad = 12;
  static const double _coverWidth = 64;
  static const double _coverHeight = 96;
  static const double _titleSize = 15;
  static const double _bodySize = 13;
  static const double _metaSize = 12;

  static double heightFor(BuildContext context) {
    final s = MediaQuery.textScalerOf(context);
    final text =
        s.scale(_titleSize) * 1.25 +
        s.scale(_bodySize) * 1.3 * 2 +
        s.scale(_metaSize) * 1.3 +
        12;
    return _pad * 2 + (text > _coverHeight ? text : _coverHeight);
  }

  static void openSeries(BuildContext context, Series series) => Navigator.of(
    context,
  ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final card = this.card;
    final (Widget leading, String title, String body) = switch (card) {
      final ActivitySeriesCard s => (
        MbCover(
          url: s.series.coverUrl,
          width: _coverWidth,
          height: _coverHeight,
          radius: 10,
          blurred: WidgetUtils.isRatingBlurred(s.series.contentRating),
          memCacheWidth: WidgetUtils.decodeWidth(context, _coverWidth),
        ),
        s.series.getDisplayTitle(SettingsManager().defaultTitleLanguage),
        ActivityText.changes(s, l10n).join(' · '),
      ),
      final ActivityBulkCard b => (
        ActivityBulkMark(
          action: b.action,
          width: _coverWidth,
          height: _coverHeight,
        ),
        ActivityText.bulk(b, l10n),
        '',
      ),
    };
    final meta = [
      ActivityText.range(context, card.startedAt, card.endedAt),
      if (card is ActivitySeriesCard && card.updateCount > 1)
        ActivityText.updates(card.updateCount, l10n),
    ].where((s) => s.isNotEmpty).join(' · ');

    final content = Container(
      height: heightFor(context),
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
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
                    ),
                    if (card is ActivitySeriesCard && card.isPrivate == true)
                      Tooltip(
                        message: l10n.translate('activity_private'),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Icon(
                            Icons.lock_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: c.text,
                    fontSize: _bodySize,
                    height: 1.3,
                  ),
                ),
                const Spacer(),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: c.textMuted,
                    fontSize: _metaSize,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (card is! ActivitySeriesCard) return content;
    return MbTappable(
      pressedScale: 0.98,
      onTap: () => openSeries(context, card.series),
      child: content,
    );
  }
}

/// Stands where a cover would for a card that covers many series.
class ActivityBulkMark extends StatelessWidget {
  final ActivityBulkAction action;
  final double width;
  final double height;
  final double iconSize;

  const ActivityBulkMark({
    super.key,
    required this.action,
    required this.width,
    required this.height,
    this.iconSize = 26,
  });

  static IconData iconFor(ActivityBulkAction action) => switch (action) {
    ActivityBulkAction.added => Icons.playlist_add_rounded,
    ActivityBulkAction.updated => Icons.edit_rounded,
    ActivityBulkAction.removed => Icons.delete_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(iconFor(action), size: iconSize, color: c.textMuted),
    );
  }
}
