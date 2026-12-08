import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_preview.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_layout_block_row.dart';
import 'package:mangabaka_app/features/series/widgets/note_editor_toolbar.dart';

/// The blocks of your public page: reorder, add, remove and set them up, or preview them.
class ProfileLayoutEditor extends StatefulWidget {
  final ProfileEditorActions actions;
  final ProfileBlockRails rails;
  final bool showErrors;
  final EdgeInsets padding;

  const ProfileLayoutEditor({
    super.key,
    required this.actions,
    required this.showErrors,
    this.rails = const PhoneProfileBlockRails(),
    this.padding = const EdgeInsets.all(16),
  });

  @override
  State<ProfileLayoutEditor> createState() => _ProfileLayoutEditorState();
}

class _ProfileLayoutEditorState extends State<ProfileLayoutEditor> {
  bool _preview = false;

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = widget.actions.controller;
    final pad = widget.padding;
    final custom = c.blocks.layoutMode == ProfileLayoutMode.custom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad.left, pad.top, pad.right, 8),
          child: Row(
            children: [
              NoteEditorModeSwitch(
                previewMode: _preview,
                writeLabel: l10n.translate('profile_edit_layout_edit'),
                previewLabel: l10n.translate('profile_edit_layout_preview'),
                onChanged: (p) => setState(() => _preview = p),
              ),
              const Spacer(),
              if (custom && !c.automaticLayout)
                Flexible(
                  child: TextButton(
                    onPressed: c.useAutomaticLayout,
                    child: Text(
                      l10n.translate('profile_edit_layout_automatic'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: _body(context, l10n)),
      ],
    );
  }

  Widget _body(BuildContext context, LocalizationService l10n) {
    final c = widget.actions.controller;
    final colors = context.colors;
    final pad = widget.padding;
    if (c.automaticLayout) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.translate('profile_edit_layout_automatic_pending'),
              style: AppTypography.sans(color: colors.textMuted, fontSize: 14),
            ),
            TextButton(
              onPressed: c.keepCustomLayout,
              child: Text(l10n.translate('profile_edit_banner_undo')),
            ),
          ],
        ),
      );
    }
    if (_preview) {
      return SingleChildScrollView(
        padding: EdgeInsets.only(top: 8, bottom: pad.bottom),
        child: ProfileBlocksView(
          blocks: layoutPreview(
            c.layout.items,
            c.blocks.blocks,
            pending: l10n.translate('profile_edit_preview_pending'),
          ),
          options: ProfileBlockOptions(rails: widget.rails, own: true),
        ),
      );
    }
    final items = c.layout.items;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, pad.bottom),
      itemCount: items.length,
      onReorderItem: (from, to) => c.editLayout((d) => d.move(from, to)),
      itemBuilder: (context, i) => ProfileLayoutBlockRow(
        key: ValueKey(items[i].id),
        index: i,
        actions: widget.actions,
        showErrors: widget.showErrors,
      ),
      footer: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MbPill(
              label: l10n.translate('profile_edit_add_block'),
              icon: Icons.add_rounded,
              onTap: c.layout.full
                  ? null
                  : () => widget.actions.addBlock(context),
            ),
            if (c.layout.full)
              Text(
                l10n
                    .translate('profile_edit_layout_full')
                    .replaceAll('{n}', '${ProfileEditRules.layoutMax}'),
                style: AppTypography.sans(
                  color: colors.textMuted,
                  fontSize: 12.5,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
