import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_progress_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/count_up.dart';
import 'package:mangabaka_app/features/transfer/widgets/cover_stream.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

class ImportMatchingPane extends StatelessWidget {
  final ImportController controller;

  const ImportMatchingPane({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final review = controller.review;
    if (review == null) return const Center(child: MbSpinner(size: 40));
    return ListenableBuilder(
      listenable: review,
      builder: (context, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _content(context, review),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ImportReview review) {
    final c = context.colors;
    final total = review.rows.length;
    return Column(
      children: [
        CoverStream(series: review.found),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            CountUp(
              value: review.matched,
              style: AppTypography.display(color: c.text, fontSize: 44),
            ),
            Text(
              ' / $total',
              style: AppTypography.display(color: c.textMuted, fontSize: 22),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          tween: Tween(end: total == 0 ? 0 : review.matched / total),
          duration: AppMotion.base,
          builder: (_, value, _) => MbProgressBar(value: value, height: 6),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 20,
          child: Text(
            _timeLeft(controller.timeLeft),
            style: AppTypography.sans(color: c.textMuted, fontSize: 13),
          ),
        ),
        const SizedBox(height: 18),
        KindCounts(review: review),
      ],
    );
  }

  static String _timeLeft(Duration? left) => switch (left) {
    null => '',
    Duration(inSeconds: < 50) => TransferLabels.tr('transfer_almost_done'),
    _ => TransferLabels.count(
      'transfer_minutes_left',
      (left.inSeconds / 60).round(),
    ),
  };
}

/// How many rows went each way so far, as they come in.
class KindCounts extends StatelessWidget {
  final ImportReview review;

  const KindCounts({super.key, required this.review});

  static const _kinds = [
    RowKind.added,
    RowKind.fills,
    RowKind.conflict,
    RowKind.choose,
    RowKind.notFound,
    RowKind.failed,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 18,
      runSpacing: 12,
      children: [
        for (final kind in _kinds)
          if (review.count(kind) > 0)
            TweenAnimationBuilder<double>(
              key: ValueKey(kind),
              tween: Tween(begin: 0, end: 1),
              duration: AppMotion.base,
              curve: AppMotion.overshoot,
              builder: (_, t, child) => Transform.scale(scale: t, child: child),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    TransferLabels.kindIcon(kind),
                    size: 18,
                    color: TransferLabels.kindColor(c, kind),
                  ),
                  const SizedBox(width: 6),
                  CountUp(
                    value: review.count(kind),
                    style: AppTypography.display(color: c.text, fontSize: 15),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    TransferLabels.kind(kind),
                    style: AppTypography.sans(color: c.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
