import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/widgets/conflict_value_cell.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// The old entry beside the new one, field by field. Tapping a value keeps it, tapping a column's
/// name keeps that whole side.
class ReviewFields extends StatelessWidget {
  final ReviewItem item;
  final void Function(EntryField field, ReviewSide side) onChoose;
  final ValueChanged<ReviewSide> onChooseAll;

  const ReviewFields({
    super.key,
    required this.item,
    required this.onChoose,
    required this.onChooseAll,
  });

  static const double _labelWidth = 78;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          const SizedBox(width: _labelWidth),
          _side(context, ReviewSide.old, 'review_old'),
          const SizedBox(width: 8),
          _side(context, ReviewSide.current, 'review_new'),
        ],
      ),
      for (final d in item.differences) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              SizedBox(
                width: _labelWidth,
                child: Text(
                  TransferLabels.field(d.field),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: context.colors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ),
              _value(context, d, ReviewSide.old, d.imported),
              const SizedBox(width: 8),
              _value(context, d, ReviewSide.current, d.library),
            ],
          ),
        ),
        if (d.field == EntryField.note && d.isConflict)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: _labelWidth),
            child: Row(children: [_both(context, d)]),
          ),
      ],
    ],
  );

  Widget _side(BuildContext context, ReviewSide side, String label) {
    final c = context.colors;
    return Expanded(
      child: InkWell(
        key: ValueKey('review_side_${item.seriesId}_${side.name}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChooseAll(side),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.fast,
            style: AppTypography.displayLabel(
              color: item.side == side ? c.accent : c.textMuted,
              fontSize: 12,
            ),
            child: Text(
              TransferLabels.tr(label).toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _value(
    BuildContext context,
    FieldDifference difference,
    ReviewSide side,
    Object? value,
  ) => _cell(
    context,
    difference,
    side,
    TransferLabels.value(difference.field, value),
    state: difference.field == EntryField.state ? '$value' : null,
  );

  Widget _both(BuildContext context, FieldDifference difference) => _cell(
    context,
    difference,
    ReviewSide.both,
    TransferLabels.tr('review_keep_both'),
  );

  Widget _cell(
    BuildContext context,
    FieldDifference difference,
    ReviewSide side,
    String text, {
    String? state,
  }) {
    final c = context.colors;
    final chosen = item.sideOf(difference);
    return Expanded(
      child: ConflictValueCell(
        key: ValueKey(
          'review_${item.seriesId}_${difference.field.name}_${side.name}',
        ),
        text: text,
        fill: state == null ? c.accent : c.forState(state),
        onFill: state == null ? c.onAccent : c.onForState(state),
        isChosen: chosen == side,
        isPassedOver: chosen != null && chosen != side,
        onTap: () => onChoose(difference.field, side),
      ),
    );
  }
}
