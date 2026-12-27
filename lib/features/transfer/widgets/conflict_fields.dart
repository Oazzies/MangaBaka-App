import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// The library beside the import, field by field. Tapping a value keeps it, tapping a column's
/// name keeps that whole side.
class ConflictFields extends StatelessWidget {
  final ImportReview review;
  final ImportRow row;
  final String sourceName;

  const ConflictFields({
    super.key,
    required this.review,
    required this.row,
    required this.sourceName,
  });

  static const double _labelWidth = 78;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          const SizedBox(width: _labelWidth),
          _side(context, Side.library, TransferLabels.tr('library')),
          const SizedBox(width: 8),
          _side(context, Side.imported, sourceName),
        ],
      ),
      for (final d in row.differences)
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
              _value(context, d, Side.library, d.library),
              const SizedBox(width: 8),
              _value(context, d, Side.imported, d.imported),
            ],
          ),
        ),
    ],
  );

  Widget _side(BuildContext context, Side side, String name) {
    final c = context.colors;
    final chosen = row.side == side;
    return Expanded(
      child: InkWell(
        key: ValueKey('side_${row.index}_${side.name}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => review.chooseSide(row, side),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.fast,
            style: AppTypography.displayLabel(
              color: chosen ? c.accent : c.textMuted,
              fontSize: 12,
            ),
            child: Text(
              name.toUpperCase(),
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
    Side side,
    Object? value,
  ) {
    final c = context.colors;
    final chosen = row.sideOf(difference);
    final isState = difference.field == EntryField.state;
    return Expanded(
      child: _ValueCell(
        key: ValueKey(
          'value_${row.index}_${difference.field.name}_${side.name}',
        ),
        text: TransferLabels.value(difference.field, value),
        fill: isState ? c.forState('$value') : c.accent,
        onFill: isState ? c.onForState('$value') : c.onAccent,
        isChosen: chosen == side,
        isPassedOver: chosen != null && chosen != side,
        onTap: () => review.choose(row, difference.field, side),
      ),
    );
  }
}

class _ValueCell extends StatelessWidget {
  final String text;
  final Color fill;
  final Color onFill;
  final bool isChosen;
  final bool isPassedOver;
  final VoidCallback onTap;

  const _ValueCell({
    super.key,
    required this.text,
    required this.fill,
    required this.onFill,
    required this.isChosen,
    required this.isPassedOver,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: isChosen,
      child: MbTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.emphasized,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: isChosen ? fill : c.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: isChosen
                        ? onFill
                        : isPassedOver
                        ? c.textMuted
                        : c.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AnimatedScale(
                scale: isChosen ? 1 : 0,
                duration: AppMotion.base,
                curve: AppMotion.overshoot,
                child: Icon(Icons.check_rounded, size: 16, color: onFill),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
