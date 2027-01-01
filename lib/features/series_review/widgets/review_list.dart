import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/widgets/review_card.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

class ReviewList extends StatelessWidget {
  final SeriesReviewController controller;
  final ValueChanged<List<ReviewItem>> onSettle;

  const ReviewList({
    super.key,
    required this.controller,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Object>[
      if (controller.unresolved > 0) controller.unresolved,
      for (final kind in ReviewKind.values)
        if (controller.of(kind) case final items when items.isNotEmpty) ...[
          kind,
          ...items,
        ],
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: rows.length,
      itemBuilder: (context, i) => switch (rows[i]) {
        final ReviewKind kind => _header(kind),
        final ReviewItem item => Padding(
          key: ValueKey('review_${item.seriesId}'),
          padding: const EdgeInsets.only(bottom: 12),
          child: ReviewCard(
            controller: controller,
            item: item,
            onSettle: () => onSettle([item]),
          ),
        ),
        _ => _unresolved(context),
      },
    );
  }

  Widget _header(ReviewKind kind) {
    final movable = kind == ReviewKind.move
        ? controller.movable
        : const <ReviewItem>[];
    return MbSectionHeader(
      title: TransferLabels.tr(switch (kind) {
        ReviewKind.combine => 'review_combine_title',
        ReviewKind.move => 'review_move_title',
        ReviewKind.removed => 'review_removed_title',
      }),
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      trailing: movable.length < 2
          ? null
          : MbPill(
              key: const ValueKey('review_move_all'),
              label: TransferLabels.tr('review_move_all'),
              emphasized: true,
              onTap: controller.isIdle ? () => onSettle(movable) : null,
            ),
    );
  }

  Widget _unresolved(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          TransferLabels.count('review_n_unresolved', controller.unresolved),
          style: AppTypography.sans(
            color: context.colors.textMuted,
            fontSize: 14,
          ),
        ),
      ),
      TextButton(
        key: const ValueKey('review_retry'),
        onPressed: controller.isIdle ? controller.load : null,
        child: controller.isLoading
            ? const MbSpinner(size: 18, strokeWidth: 2)
            : Text(TransferLabels.tr('retry')),
      ),
    ],
  );
}
