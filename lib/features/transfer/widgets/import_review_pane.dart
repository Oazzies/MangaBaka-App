import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/count_up.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_options.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_row_tile.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_notice.dart';

/// What the import is about to do, row by row. The button at the bottom is the go-ahead.
class ImportReviewPane extends StatefulWidget {
  final ImportController controller;
  final ValueChanged<ImportRow> onOpenRow;
  final VoidCallback onResolve;
  final VoidCallback onImport;

  const ImportReviewPane({
    super.key,
    required this.controller,
    required this.onOpenRow,
    required this.onResolve,
    required this.onImport,
  });

  @override
  State<ImportReviewPane> createState() => _ImportReviewPaneState();
}

class _ImportReviewPaneState extends State<ImportReviewPane> {
  /// Below this the filters scroll along, or a phone on its side has no room left for the rows.
  static const double _shortBelow = 420;

  RowKind? _filter;

  late final ImportReview _review = widget.controller.review!;

  /// Fixed when the review opens, so rows stay put while they are being sorted out.
  late final List<ImportRow> _rows = _review.inReviewOrder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _review,
    builder: (context, _) {
      if (_filter != null && _review.count(_filter!) == 0) _filter = null;
      final rows = _filter == null
          ? _rows
          : [
              for (final row in _rows)
                if (_review.kindOf(row) == _filter) row,
            ];
      return DerivedLayoutBuilder<bool>(
        derive: (constraints) => constraints.maxHeight < _shortBelow,
        builder: (context, isShort) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isShort) _filters(),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: rows.length + 1,
                itemBuilder: (context, i) => i == 0
                    ? Column(
                        children: [if (isShort) _filters(), _head(context)],
                      )
                    : MbEntrance(
                        index: i,
                        child: ImportRowTile(
                          key: ValueKey('import_row_${rows[i - 1].index}'),
                          review: _review,
                          row: rows[i - 1],
                          onTap: () => widget.onOpenRow(rows[i - 1]),
                        ),
                      ),
              ),
            ),
            _Footer(review: _review, onImport: widget.onImport),
          ],
        ),
      );
    },
  );

  Widget _filters() => MbPillStrip(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    pills: [
      MbPill(
        key: const ValueKey('review_all'),
        label: TransferLabels.tr('all'),
        trailingText: '${_rows.length}',
        selected: _filter == null,
        onTap: () => setState(() => _filter = null),
      ),
      for (final kind in RowKind.values)
        if (_review.count(kind) > 0)
          MbPill(
            key: ValueKey('review_${kind.name}'),
            icon: TransferLabels.kindIcon(kind),
            label: TransferLabels.kind(kind),
            trailingText: '${_review.count(kind)}',
            selected: _filter == kind,
            onTap: () => setState(() => _filter = kind),
          ),
    ],
  );

  Widget _head(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TransferNotice(
          text: switch (widget.controller.errorKey) {
            null => null,
            final key => TransferLabels.tr('transfer_not_started', {
              'reason': TransferLabels.tr(key),
            }),
          },
          padding: const EdgeInsets.only(bottom: 10),
        ),
        ImportOptions(review: _review),
        _Attention(
          kind: RowKind.conflict,
          count: _review.unresolved,
          action: TransferLabels.tr('transfer_resolve'),
          onTap: widget.onResolve,
        ),
        _Attention(
          kind: RowKind.failed,
          count: _review.count(RowKind.failed),
          action: TransferLabels.tr('retry'),
          onTap: widget.controller.retryFailed,
        ),
      ],
    ),
  );
}

/// Folds away once there is nothing left to do about it.
class _Attention extends StatelessWidget {
  final RowKind kind;
  final int count;
  final String action;
  final VoidCallback onTap;

  const _Attention({
    required this.kind,
    required this.count,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = TransferLabels.kindColor(c, kind);
    return MbReveal(
      child: count == 0
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                child: InkWell(
                  key: ValueKey('attention_${kind.name}'),
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(TransferLabels.kindIcon(kind), color: color),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  TransferLabels.kind(kind),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.sans(
                                    color: c.text,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              CountUp(
                                value: count,
                                style: AppTypography.display(
                                  color: c.text,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          action.toUpperCase(),
                          style: AppTypography.display(
                            color: color,
                            fontSize: 13,
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: color),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _Footer extends StatelessWidget {
  final ImportReview review;
  final VoidCallback onImport;

  const _Footer({required this.review, required this.onImport});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final plan = review.plan;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppConstants.largeRadius),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
          child: Row(
            children: [
              _count(context, plan.added, RowKind.added),
              const SizedBox(width: 18),
              _count(context, plan.changed, RowKind.fills),
              const SizedBox(width: 16),
              Expanded(
                child: MbPrimaryButton(
                  key: const ValueKey('review_import'),
                  label: TransferLabels.tr('import_tab'),
                  onPressed: plan.changes.isEmpty ? null : onImport,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _count(BuildContext context, int n, RowKind kind) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CountUp(
          value: n,
          style: AppTypography.display(
            color: n == 0 ? c.textMuted : c.text,
            fontSize: 20,
          ),
        ),
        Text(
          TransferLabels.kind(kind),
          style: AppTypography.sans(color: c.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}
