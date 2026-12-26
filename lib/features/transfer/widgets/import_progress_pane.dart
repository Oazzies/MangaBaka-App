import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_progress_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// The backup, the import and the check, one after the other.
class ImportProgressPane extends StatelessWidget {
  final ImportController controller;

  const ImportProgressPane({super.key, required this.controller});

  static String _label(ImportStep step) => TransferLabels.tr(switch (step) {
    ImportStep.backingUp => 'transfer_step_backup',
    ImportStep.writing => 'transfer_step_import',
    ImportStep.checking => 'transfer_step_check',
  });

  static IconData _icon(ImportStep step) => switch (step) {
    ImportStep.backingUp => Icons.shield_outlined,
    ImportStep.writing => Icons.file_download_rounded,
    ImportStep.checking => Icons.fact_check_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final total = controller.review?.plan.changes.length ?? 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final step in ImportStep.values)
                _StepRow(
                  icon: _icon(step),
                  label: _label(step),
                  isDone: step.index < controller.step.index,
                  isActive: step == controller.step,
                ),
              const SizedBox(height: 24),
              AnimatedOpacity(
                duration: AppMotion.base,
                opacity: controller.step == ImportStep.backingUp ? 0 : 1,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(
                    end: total == 0 ? 0 : controller.written / total,
                  ),
                  duration: AppMotion.slow,
                  curve: AppMotion.enter,
                  builder: (_, value, _) =>
                      MbProgressBar(value: value, height: 6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDone;
  final bool isActive;

  const _StepRow({
    required this.icon,
    required this.label,
    required this.isDone,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedOpacity(
      duration: AppMotion.base,
      opacity: isDone || isActive ? 1 : 0.35,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AnimatedContainer(
              duration: AppMotion.base,
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDone ? c.accent : c.surfaceRaised,
                shape: BoxShape.circle,
              ),
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                switchInCurve: AppMotion.overshoot,
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: isActive
                    ? const MbSpinner(size: 24, strokeWidth: 2.5)
                    : Icon(
                        isDone ? Icons.check_rounded : icon,
                        key: ValueKey(isDone),
                        color: isDone ? c.onAccent : c.textMuted,
                      ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
