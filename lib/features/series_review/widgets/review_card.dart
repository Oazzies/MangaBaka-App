import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/widgets/review_fields.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// One old entry with what can be done about it.
class ReviewCard extends StatelessWidget {
  final SeriesReviewController controller;
  final ReviewItem item;

  /// Carries out what the kind of [item] asks for.
  final VoidCallback onSettle;

  const ReviewCard({
    super.key,
    required this.controller,
    required this.item,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final target = item.target;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SeriesRow(
            series: item.series,
            detail: _progress(item.entry.values),
            trailing: controller.isWorkingOn(item)
                ? const MbSpinner(size: 20, strokeWidth: 2)
                : null,
          ),
          if (target != null) ...[
            const SizedBox(height: 8),
            _SeriesRow(
              series: target,
              detail: switch (item.current) {
                final current? => _progress(current.values),
                null => null,
              },
              isTarget: true,
            ),
          ],
          if (item.differences.isNotEmpty) ...[
            const SizedBox(height: 6),
            ReviewFields(
              item: item,
              onChoose: (field, side) => controller.choose(item, field, side),
              onChooseAll: (side) => controller.chooseAll(item, side),
            ),
          ],
          const SizedBox(height: 14),
          _buttons(),
        ],
      ),
    );
  }

  Widget _buttons() {
    final id = item.seriesId;
    final settle = controller.isIdle ? onSettle : null;
    return switch (item.kind) {
      ReviewKind.combine => MbPrimaryButton(
        key: ValueKey('review_settle_$id'),
        label: item.isResolved
            ? TransferLabels.tr('review_combine')
            : TransferLabels.count('review_n_open', item.open),
        onPressed: item.isResolved ? settle : null,
      ),
      ReviewKind.move => MbSecondaryButton(
        key: ValueKey('review_settle_$id'),
        label: TransferLabels.tr('review_move'),
        onPressed: settle,
      ),
      ReviewKind.removed => Row(
        children: [
          Expanded(
            child: MbSecondaryButton(
              key: ValueKey('review_keep_$id'),
              label: TransferLabels.tr('review_keep'),
              onPressed: controller.isIdle ? () => controller.keep(item) : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MbSecondaryButton(
              key: ValueKey('review_settle_$id'),
              label: TransferLabels.tr('review_remove'),
              onPressed: settle,
            ),
          ),
        ],
      ),
    };
  }

  static String _progress(EntryValues values) => [
    TransferLabels.value(EntryField.state, values.state),
    if (values.volume case final volume?)
      TransferLabels.tr('activity_volume', {'to': volume}),
    if (values.chapter case final chapter?)
      TransferLabels.tr('activity_chapter', {'to': chapter}),
  ].join(' · ');
}

class _SeriesRow extends StatelessWidget {
  final Series series;
  final String? detail;
  final bool isTarget;
  final Widget? trailing;

  const _SeriesRow({
    required this.series,
    required this.detail,
    this.isTarget = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        if (isTarget)
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8),
            child: Icon(
              Icons.subdirectory_arrow_right_rounded,
              size: 20,
              color: c.textMuted,
            ),
          ),
        MbCover(
          url: series.coverUrl,
          width: 40,
          radius: 8,
          memCacheWidth: 120,
          blurred: WidgetUtils.isRatingBlurred(series.contentRating),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                series.getDisplayTitle(SettingsManager().defaultTitleLanguage),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detail case final text?) ...[
                const SizedBox(height: 2),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(color: c.textMuted, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
        if (trailing case final widget?) ...[const SizedBox(width: 12), widget],
      ],
    );
  }
}
