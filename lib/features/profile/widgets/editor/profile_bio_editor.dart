import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/editor_field_style.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/series/widgets/note_editor_toolbar.dart';
import 'package:mangabaka_app/features/series/widgets/note_markdown_helpers.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';

/// The bio in markdown, written and previewed the way a series note is.
class ProfileBioEditor extends StatefulWidget {
  final TextEditingController controller;

  const ProfileBioEditor({super.key, required this.controller});

  @override
  State<ProfileBioEditor> createState() => _ProfileBioEditorState();
}

class _ProfileBioEditorState extends State<ProfileBioEditor> {
  final FocusNode _focus = FocusNode();
  bool _preview = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _wrap(String before, String after, String placeholder) =>
      NoteMarkdownHelper.wrapSelection(
        widget.controller,
        _focus,
        before,
        after,
        placeholder,
      );

  void _prefix(String prefix) =>
      NoteMarkdownHelper.prefixLine(widget.controller, _focus, prefix);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final text = widget.controller.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorFieldLabel(
          l10n.translate('profile_edit_bio'),
          trailing: NoteEditorModeSwitch(
            previewMode: _preview,
            writeLabel: l10n.translate('series_note_write'),
            previewLabel: l10n.translate('series_note_preview'),
            onChanged: (preview) {
              setState(() => _preview = preview);
              if (!preview) _focus.requestFocus();
            },
          ),
        ),
        if (!_preview) ...[
          NoteMarkdownToolbar(
            onBold: () => _wrap('**', '**', 'bold'),
            onItalic: () => _wrap('*', '*', 'italic'),
            onStrike: () => _wrap('~~', '~~', 'text'),
            onHeading: () => _prefix('# '),
            onBullet: () => _prefix('- '),
            onQuote: () => _prefix('> '),
            onCode: () => _wrap('`', '`', 'code'),
            onLink: () =>
                NoteMarkdownHelper.insertLink(widget.controller, _focus),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: widget.controller,
            focusNode: _focus,
            minLines: 5,
            maxLines: 12,
            maxLength: ProfileEditRules.bioMax,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: AppTypography.sans(
              color: c.text,
              fontSize: 14,
              height: 1.45,
            ),
            decoration: editorInputDecoration(
              context,
              hint: l10n.translate('profile_edit_bio_hint'),
            ),
          ),
        ] else
          Container(
            constraints: const BoxConstraints(minHeight: 150),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: text.isEmpty
                ? Text(
                    l10n.translate('series_note_preview_empty'),
                    style: AppTypography.sans(
                      color: c.textMuted,
                      fontSize: 13.5,
                    ),
                  )
                : SeriesNoteMarkdown(
                    data: text,
                    imageBuilder: ProfileBioImage.builder,
                  ),
          ),
      ],
    );
  }
}
