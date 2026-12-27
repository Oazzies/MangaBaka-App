import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/widgets/count_up.dart';
import 'package:mangabaka_app/features/transfer/widgets/success_burst.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

class ImportDonePane extends StatelessWidget {
  final ImportOutcome outcome;
  final bool hasReport;
  final bool isUndoing;
  final VoidCallback onClose;
  final VoidCallback onUndo;
  final VoidCallback onSaveReport;

  /// Null when the import did not come from Mihon.
  final VoidCallback? onSaveMihon;

  const ImportDonePane({
    super.key,
    required this.outcome,
    required this.hasReport,
    required this.isUndoing,
    required this.onClose,
    required this.onUndo,
    required this.onSaveReport,
    required this.onSaveMihon,
  });

  static const double _columnWidth = 400;
  static const double _besideFrom = 640;
  static const double _shortBelow = 480;

  @override
  Widget build(BuildContext context) => DerivedLayoutBuilder<bool>(
    derive: (constraints) =>
        constraints.maxHeight < _shortBelow &&
        constraints.maxWidth >= _besideFrom,
    builder: (context, beside) => Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: beside
            ? Row(
                children: [
                  Expanded(child: _result()),
                  const SizedBox(width: 24),
                  Expanded(child: _actions(context)),
                ],
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _columnWidth),
                child: Column(
                  children: [
                    _result(),
                    const SizedBox(height: 40),
                    _actions(context),
                  ],
                ),
              ),
      ),
    ),
  );

  Widget _result() => Column(
    children: [
      SuccessBurst(isComplete: _isComplete(outcome)),
      const SizedBox(height: 24),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Result(
            count: outcome.added.length,
            label: TransferLabels.tr('transfer_added'),
          ),
          const SizedBox(width: 40),
          _Result(
            count: outcome.changed.length,
            label: TransferLabels.tr('transfer_kind_updated'),
          ),
        ],
      ),
      for (final (i, line) in _problems(outcome).indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 20 : 0),
          child: _Problem(text: line),
        ),
    ],
  );

  Widget _actions(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MbPrimaryButton(
        key: const ValueKey('done_close'),
        label: TransferLabels.tr('done'),
        onPressed: isUndoing ? null : onClose,
      ),
      if (onSaveMihon != null) ...[
        const SizedBox(height: 10),
        MbSecondaryButton(
          key: const ValueKey('done_mihon'),
          icon: Icons.download_rounded,
          label: TransferLabels.tr('transfer_mihon_tracking'),
          onPressed: onSaveMihon,
        ),
      ],
      if (hasReport) ...[
        const SizedBox(height: 10),
        MbSecondaryButton(
          key: const ValueKey('done_report'),
          icon: Icons.receipt_long_rounded,
          label: TransferLabels.tr('transfer_save_report'),
          onPressed: onSaveReport,
        ),
      ],
      if (outcome.succeeded > 0 || !outcome.isVerified) ...[
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            key: const ValueKey('done_undo'),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.textMuted,
              minimumSize: const Size(0, 48),
            ),
            onPressed: isUndoing ? null : onUndo,
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: Text(TransferLabels.tr('transfer_undo_import')),
          ),
        ),
      ],
    ],
  );

  static bool _isComplete(ImportOutcome outcome) =>
      outcome.isVerified && outcome.failed.isEmpty && outcome.error == null;

  static List<String> _problems(ImportOutcome outcome) => [
    if (outcome.failed.isNotEmpty)
      TransferLabels.count('transfer_n_failed', outcome.failed.length),
    if (outcome.movedOn.isNotEmpty)
      TransferLabels.count('transfer_n_moved_on', outcome.movedOn.length),
    if (!outcome.isVerified) TransferLabels.tr('transfer_not_verified'),
  ];
}

class _Result extends StatelessWidget {
  final int count;
  final String label;

  const _Result({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        CountUp(
          value: count,
          style: AppTypography.display(color: c.text, fontSize: 40),
        ),
        Text(label, style: AppTypography.sans(color: c.textMuted)),
      ],
    );
  }
}

class _Problem extends StatelessWidget {
  final String text;

  const _Problem({required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MbEntrance(
      index: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: c.warning),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: AppTypography.sans(color: c.text, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
