import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/transfer/controllers/export_controller.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/widgets/count_up.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_notice.dart';

class ExportPane extends StatelessWidget {
  final ExportController controller;
  final bool isSaving;
  final VoidCallback onSave;

  /// Null where a file is only ever saved.
  final VoidCallback? onShare;

  const ExportPane({
    super.key,
    required this.controller,
    required this.isSaving,
    required this.onSave,
    required this.onShare,
  });

  static const double _fourFrom = 640;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              TransferNotice(
                text: switch (controller.errorKey) {
                  null => null,
                  final key => TransferLabels.tr(key),
                },
                padding: const EdgeInsets.only(bottom: 12),
              ),
              MbSectionHeader(
                title: TransferLabels.tr('export_format'),
                padding: const EdgeInsets.only(bottom: 12),
              ),
              _formats(),
              MbSectionHeader(
                title: TransferLabels.tr('transfer_statuses'),
                padding: const EdgeInsets.only(top: 28, bottom: 12),
              ),
              _statuses(context),
              _leftOut(context),
            ],
          ),
        ),
        _footer(context),
      ],
    ),
  );

  Widget _formats() => DerivedLayoutBuilder<int>(
    derive: (constraints) => constraints.maxWidth >= _fourFrom ? 4 : 2,
    builder: (context, columns) => Column(
      children: [
        for (var i = 0; i < ExportFormat.values.length; i += columns)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: 10),
                  Expanded(
                    child: MbEntrance(
                      index: j,
                      child: _FormatCard(
                        key: ValueKey('export_${ExportFormat.values[j].name}'),
                        format: ExportFormat.values[j],
                        selected: controller.format == ExportFormat.values[j],
                        onTap: () => controller.format = ExportFormat.values[j],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );

  Widget _statuses(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, tab) in LibraryScreenConstants.tabs.indexed)
          MbEntrance(
            index: i + ExportFormat.values.length,
            child: MbPill(
              key: ValueKey('export_state_${tab.key}'),
              label: TransferLabels.tr(tab.key),
              trailingText: controller.isLoaded
                  ? '${controller.count(tab.key)}'
                  : null,
              selected: controller.includes(tab.key),
              color: c.forState(tab.key),
              onColor: c.onForState(tab.key),
              onTap: () => controller.toggle(tab.key),
            ),
          ),
      ],
    );
  }

  Widget _leftOut(BuildContext context) {
    final leftOut = controller.result?.leftOut ?? const [];
    final c = context.colors;
    return MbReveal(
      child: leftOut.isEmpty
          ? null
          : Theme(
              data: Theme.of(context).copyWith(dividerColor: c.background),
              child: ExpansionTile(
                key: const ValueKey('export_left_out'),
                tilePadding: const EdgeInsets.only(top: 16),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                iconColor: c.textMuted,
                collapsedIconColor: c.textMuted,
                leading: Icon(Icons.error_outline_rounded, color: c.warning),
                title: Text(
                  TransferLabels.count('transfer_n_left_out', leftOut.length),
                  style: AppTypography.sans(color: c.text, fontSize: 14.5),
                ),
                children: [
                  Text(
                    leftOut.join('\n'),
                    style: AppTypography.sans(
                      color: c.textMuted,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _footer(BuildContext context) {
    final c = context.colors;
    final count = controller.result?.count ?? 0;
    final canSave = count > 0 && !isSaving;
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountUp(
                    value: count,
                    style: AppTypography.display(
                      color: count == 0 ? c.textMuted : c.text,
                      fontSize: 20,
                    ),
                  ),
                  Text(
                    TransferLabels.tr('lists_col_series'),
                    style: AppTypography.sans(color: c.textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: controller.errorKey != null
                    ? MbPrimaryButton(
                        key: const ValueKey('export_retry'),
                        label: TransferLabels.tr('retry'),
                        onPressed: controller.load,
                      )
                    : MbPrimaryButton(
                        key: const ValueKey('export_save'),
                        icon: Icons.download_rounded,
                        label: TransferLabels.tr('save'),
                        busy: isSaving || controller.isLoading,
                        onPressed: canSave ? onSave : null,
                      ),
              ),
              if (onShare != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  key: const ValueKey('export_share'),
                  tooltip: TransferLabels.tr('share'),
                  icon: const Icon(Icons.share_rounded),
                  color: c.text,
                  onPressed: canSave ? onShare : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FormatCard extends StatelessWidget {
  final ExportFormat format;
  final bool selected;
  final VoidCallback onTap;

  const _FormatCard({
    super.key,
    required this.format,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.text;
    return Semantics(
      button: true,
      selected: selected,
      child: MbTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.emphasized,
          height: 84,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? c.accent : c.surface,
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                TransferLabels.formatIcon(format),
                size: 22,
                color: selected ? c.onAccent : c.accent,
              ),
              Text(
                TransferLabels.format(format),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
