import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/lists/widgets/list_action_menu.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

enum BackupAction { undo, restore, save }

class BackupsSection extends StatelessWidget {
  final BackupsController controller;
  final void Function(BackupInfo backup, BackupAction action) onAction;

  const BackupsSection({
    super.key,
    required this.controller,
    required this.onAction,
  });

  static const int _shown = 3;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MbReveal(
      child: controller.items.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MbSectionHeader(
                  title: TransferLabels.tr('transfer_backups'),
                  padding: const EdgeInsets.only(top: 28, bottom: 6),
                ),
                for (final backup in controller.items.take(_shown))
                  _BackupRow(
                    key: ValueKey('backup_${backup.id}'),
                    backup: backup,
                    busy: controller.isUndoing,
                    onAction: (action) => onAction(backup, action),
                  ),
              ],
            ),
    ),
  );
}

class _BackupRow extends StatelessWidget {
  final BackupInfo backup;
  final bool busy;
  final ValueChanged<BackupAction> onAction;

  const _BackupRow({
    super.key,
    required this.backup,
    required this.busy,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final at = backup.at.toLocal();
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.history_rounded, size: 20, color: c.textMuted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppDateUtils.formatDay(at)} · '
                '${AppDateUtils.formatTime(at, use24h: MediaQuery.alwaysUse24HourFormatOf(context))}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                TransferLabels.count('transfer_n_series', backup.entries),
                style: AppTypography.sans(color: c.textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (backup.canUndo)
          busy
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: MbSpinner(size: 20, strokeWidth: 2),
                )
              : TextButton.icon(
                  key: const ValueKey('backup_undo'),
                  style: TextButton.styleFrom(foregroundColor: c.accent),
                  onPressed: () => onAction(BackupAction.undo),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: Text(TransferLabels.tr('transfer_undo')),
                ),
        Builder(
          builder: (button) => IconButton(
            key: const ValueKey('backup_menu'),
            icon: Icon(Icons.more_vert_rounded, color: c.textMuted),
            onPressed: busy ? null : () => _menu(button),
          ),
        ),
      ],
    );
  }

  void _menu(BuildContext button) => showListActionMenu<BackupAction>(
    button,
    anchor: globalRectOf(button),
    items: [
      ListMenuItem(
        value: BackupAction.restore,
        label: TransferLabels.tr('transfer_restore'),
        icon: Icons.settings_backup_restore_rounded,
      ),
      ListMenuItem(
        value: BackupAction.save,
        label: TransferLabels.tr('transfer_save_copy'),
        icon: Icons.download_rounded,
      ),
    ],
    onSelected: onAction,
  );
}
