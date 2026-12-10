import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/editor_field_style.dart';

String linkProblemText(LinkProblem problem, LocalizationService l10n) =>
    switch (problem) {
      LinkProblem.notHttp => l10n.translate('profile_edit_link_not_http'),
      LinkProblem.tooLong =>
        l10n
            .translate('profile_edit_link_too_long')
            .replaceAll('{n}', '${ProfileEditRules.linkMax}'),
      LinkProblem.tooMany =>
        l10n
            .translate('profile_edit_link_too_many')
            .replaceAll('{n}', '${ProfileEditRules.linksMax}'),
    };

class ProfileLinksEditor extends StatelessWidget {
  final ProfileEditorController controller;
  final bool showErrors;

  const ProfileLinksEditor({
    super.key,
    required this.controller,
    required this.showErrors,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final links = controller.links;
    final problem = showErrors ? controller.linkProblem : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorFieldLabel(l10n.translate('profile_edit_links')),
        for (final (i, link) in links.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: ObjectKey(link),
                    controller: link,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    style: AppTypography.sans(color: c.text, fontSize: 14),
                    decoration: editorInputDecoration(
                      context,
                      hint: 'https://',
                      error: problem != null && problem.$1 == i
                          ? linkProblemText(problem.$2, l10n)
                          : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.translate('profile_edit_remove_link'),
                  icon: Icon(Icons.close_rounded, color: c.textMuted),
                  onPressed: () => controller.removeLink(i),
                ),
              ],
            ),
          ),
        if (links.length < ProfileEditRules.linksMax)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: controller.addLink,
              icon: Icon(Icons.add_link_rounded, color: c.accent),
              label: Text(
                l10n.translate('profile_edit_add_link'),
                style: AppTypography.sans(
                  color: c.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
