import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_text.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

const double _spacing = 8;
const EdgeInsets _pad = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
const double _titleSize = 15;
const double _metaSize = 12;
const double _lineHeight = 1.35;
const double _lineGap = 4;

/// Holds on to the word before it, so a wrapped line never starts with the dot.
const String _dot = '\u00A0· ';

/// The sessions of one series, without the cover and title a mixed feed needs.
class SliverSeriesHistory extends StatelessWidget {
  final List<ActivityCard> cards;

  const SliverSeriesHistory({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    final sessions = cards.whereType<ActivitySeriesCard>().toList();
    return SliverList.separated(
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: _spacing),
      itemBuilder: (context, i) => MbEntrance(
        key: ValueKey(sessions[i].id),
        index: i,
        child: SeriesHistoryTile(card: sessions[i]),
      ),
      findItemIndexCallback: (key) {
        final id = (key as ValueKey<String>).value;
        final i = sessions.indexWhere((s) => s.id == id);
        return i < 0 ? null : i;
      },
    );
  }
}

class SeriesHistoryTile extends StatelessWidget {
  final ActivitySeriesCard card;

  const SeriesHistoryTile({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final changes = ActivityText.changes(card, l10n);
    final updates = ActivityText.updates(card.updateCount, l10n);
    final meta = [
      ActivityText.range(context, card.startedAt, card.endedAt),
      if (card.updateCount > 1 && changes.isNotEmpty) updates,
    ].where((s) => s.isNotEmpty).join(_dot);

    return _Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            changes.isEmpty ? updates : changes.join(_dot),
            style: AppTypography.sans(
              color: c.text,
              fontSize: _titleSize,
              fontWeight: FontWeight.w600,
              height: _lineHeight,
            ),
          ),
          const SizedBox(height: _lineGap),
          Text(
            meta,
            style: AppTypography.sans(
              color: c.textMuted,
              fontSize: _metaSize,
              height: _lineHeight,
            ),
          ),
        ],
      ),
    );
  }
}

class SliverSeriesHistorySkeletons extends StatelessWidget {
  const SliverSeriesHistorySkeletons({super.key});

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.textScalerOf(context);
    final height =
        _pad.vertical +
        (s.scale(_titleSize) + s.scale(_metaSize)) * _lineHeight +
        _lineGap;
    return SliverList.separated(
      itemCount: 8,
      separatorBuilder: (_, _) => const SizedBox(height: _spacing),
      itemBuilder: (_, _) => _Surface(height: height),
    );
  }
}

/// When the user started and finished, as their library entry has it; nothing when it has neither.
class SeriesHistoryDates extends StatelessWidget {
  final EntryValues entry;

  const SeriesHistoryDates({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final dates = [
      if (entry.startDate case final day?) ('transfer_field_started', day),
      if (entry.finishDate case final day?) ('transfer_field_finished', day),
    ];
    if (dates.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: _spacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (label, day)) in dates.indexed) ...[
            if (i > 0) const SizedBox(width: _spacing),
            Expanded(
              child: _Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.translate(label).toUpperCase(),
                      style: AppTypography.displayLabel(
                        color: c.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppDateUtils.formatFullDate(day),
                      style: AppTypography.sans(
                        color: c.text,
                        fontSize: _titleSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget? child;
  final double? height;

  const _Surface({this.child, this.height});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: height,
    padding: _pad,
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
    ),
    child: child,
  );
}
