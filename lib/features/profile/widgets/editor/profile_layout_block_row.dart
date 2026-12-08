import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_draft.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/block_type_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';

/// One block of the layout: its type, the title it was given, and what can be done with it.
class ProfileLayoutBlockRow extends StatelessWidget {
  final int index;
  final ProfileEditorActions actions;
  final bool showErrors;

  const ProfileLayoutBlockRow({
    super.key,
    required this.index,
    required this.actions,
    required this.showErrors,
  });

  ProfileEditorController get _c => actions.controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final item = _c.layout.items[index];
    final broken = showErrors && _c.layoutProblems.any((p) => p.index == index);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: broken ? c.error : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Tooltip(
                  message: l10n.translate('profile_edit_reorder'),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: c.textMuted,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _BlockLabel(item: item, controller: _c),
              ),
              if (_editable(item))
                IconButton(
                  tooltip: l10n.translate('profile_edit_block_settings'),
                  icon: Icon(Icons.edit_rounded, color: c.text, size: 20),
                  onPressed: () => actions.editBlock(context, index),
                ),
              IconButton(
                tooltip: l10n.translate('profile_edit_remove_block'),
                icon: Icon(Icons.close_rounded, color: c.textMuted, size: 20),
                onPressed: () => _c.editLayout((d) => d.removeAt(index)),
              ),
            ],
          ),
          if (item.columnsEditableIn(_c.catalog))
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Column(
                children: [
                  for (var col = 0; col < LayoutItem.columnCount; col++)
                    _ColumnSlot(
                      index: index,
                      column: col,
                      actions: actions,
                      broken:
                          showErrors &&
                          _c.layoutProblems.any(
                            (p) => p.index == index && p.column == col,
                          ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  bool _editable(LayoutItem item) {
    final type = item.typeIn(_c.catalog);
    if (type == null || item.isSplit) return false;
    return BlockConfigSchema.fromJson(
      type.configSchema,
    ).fields.any((f) => f.editable);
  }
}

class _BlockLabel extends StatelessWidget {
  final LayoutItem item;
  final ProfileEditorController controller;

  const _BlockLabel({required this.item, required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final key =
        item.key ??
        controller.blocks.blocks.where((b) => b.id == item.id).firstOrNull?.key;
    final title = item.config['title']?.toString().trim() ?? '';
    return Row(
      children: [
        Icon(blockTypeIcon(key), color: c.accent, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                blockTypeLabel(key),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (title.isNotEmpty)
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(color: c.textMuted, fontSize: 12.5),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ColumnSlot extends StatelessWidget {
  final int index;
  final int column;
  final ProfileEditorActions actions;
  final bool broken;

  const _ColumnSlot({
    required this.index,
    required this.column,
    required this.actions,
    required this.broken,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final controller = actions.controller;
    final inner = controller.layout.items[index].columns[column];
    final type = inner?.typeIn(controller.catalog);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: broken ? Border.all(color: c.error) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: inner == null
                ? Text(
                    l10n.translate(
                      column == 0
                          ? 'profile_edit_column_left'
                          : 'profile_edit_column_right',
                    ),
                    style: AppTypography.sans(color: c.textMuted, fontSize: 13),
                  )
                : _BlockLabel(item: inner, controller: controller),
          ),
          if (inner == null)
            IconButton(
              tooltip: l10n.translate('profile_edit_column_add'),
              icon: Icon(Icons.add_rounded, color: c.accent),
              onPressed: () =>
                  actions.addBlock(context, split: index, column: column),
            )
          else ...[
            if (type != null &&
                BlockConfigSchema.fromJson(
                  type.configSchema,
                ).fields.any((f) => f.editable))
              IconButton(
                tooltip: l10n.translate('profile_edit_block_settings'),
                icon: Icon(Icons.edit_rounded, color: c.text, size: 20),
                onPressed: () =>
                    actions.editBlock(context, index, column: column),
              ),
            IconButton(
              tooltip: l10n.translate('profile_edit_column_clear'),
              icon: Icon(Icons.close_rounded, color: c.textMuted, size: 20),
              onPressed: () => controller.editLayout(
                (d) => d.setColumn(index, column, null),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
