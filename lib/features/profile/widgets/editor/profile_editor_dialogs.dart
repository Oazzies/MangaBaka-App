import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String body,
  required String cancel,
  required String confirm,
  bool danger = false,
}) async {
  final l10n = LocalizationService();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.colors.surface,
      title: Text(l10n.translate(title)),
      content: Text(l10n.translate(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.translate(cancel)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            l10n.translate(confirm),
            style: danger ? TextStyle(color: context.colors.error) : null,
          ),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<bool> confirmDiscardProfileEdits(
  BuildContext context, {
  required bool partlySaved,
}) => _ask(
  context,
  title: 'profile_edit_discard_title',
  body: partlySaved
      ? 'profile_edit_discard_partly_saved_body'
      : 'profile_edit_discard_body',
  cancel: 'profile_edit_keep_editing',
  confirm: 'profile_edit_discard',
  danger: true,
);

Future<bool> askReloadProfileLayout(BuildContext context) => _ask(
  context,
  title: 'profile_edit_tab_layout',
  body: 'profile_edit_error_newer_blocks',
  cancel: 'cancel',
  confirm: 'profile_edit_reload_layout',
);
