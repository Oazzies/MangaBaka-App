import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/palette/mb_theme_spec.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/appearance/screens/theme_editor.dart';

class ThemeActions {
  ThemeActions._();

  static LocalizationService get _l10n => LocalizationService();
  static ThemeController get _themes => ThemeController();

  static Future<void> create(BuildContext context) {
    final current = context.colors;
    final count = _themes.customThemes.length + 1;
    return ThemeEditor.open(
      context,
      MbThemeSpec(
        id: MbThemeSpec.newId(),
        name: '${_l10n.translate('theme_editor_new_name')} $count',
        background: current.background,
        accent: current.accent,
      ),
      isNew: true,
    );
  }

  static Future<void> edit(BuildContext context, MbThemeSpec spec) =>
      ThemeEditor.open(context, spec);

  static Future<void> duplicate(MbThemeSpec spec) => _themes.saveCustom(
    spec.copyWith(id: MbThemeSpec.newId(), name: '${spec.name} 2'),
  );

  static Future<void> share(BuildContext context, MbThemeSpec spec) async {
    await Clipboard.setData(ClipboardData(text: spec.toShareCode()));
    if (context.mounted) {
      AppSnackBar.show(context, _l10n.translate('theme_code_copied'));
    }
  }

  static Future<void> delete(BuildContext context, MbThemeSpec spec) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_l10n.translate('theme_delete').toUpperCase()),
        content: Text(
          _l10n
              .translate('theme_delete_confirm')
              .replaceAll('{name}', spec.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.textMuted),
            child: Text(_l10n.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            child: Text(_l10n.translate('theme_delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) await _themes.deleteCustom(spec.id);
  }

  static Future<void> import(BuildContext context) async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final prefill = (clip?.text ?? '').trim().startsWith('mbtheme1:')
        ? clip!.text!.trim()
        : '';
    if (!context.mounted) return;
    final code = await showDialog<String>(
      context: context,
      builder: (_) => _ImportDialog(prefill: prefill),
    );
    if (code == null || code.trim().isEmpty) return;
    final spec = await _themes.importShareCode(code);
    if (!context.mounted) return;
    if (spec == null) {
      AppSnackBar.show(
        context,
        _l10n.translate('theme_import_invalid'),
        isError: true,
      );
      return;
    }
    await _themes.apply(spec.id, spec.brightness);
    if (context.mounted) {
      AppSnackBar.show(context, _l10n.translate('theme_imported'));
    }
  }

  static Future<void> showCustomMenu(
    BuildContext context,
    MbThemeSpec spec,
    Offset position,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final c = context.colors;
    PopupMenuItem<String> item(
      String value,
      IconData icon,
      String key, {
      Color? color,
    }) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color ?? c.textMuted),
          const SizedBox(width: 12),
          Text(_l10n.translate(key), style: TextStyle(color: color)),
        ],
      ),
    );

    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        item('edit', Icons.edit_rounded, 'theme_edit'),
        item('duplicate', Icons.copy_all_rounded, 'theme_duplicate'),
        item('share', Icons.copy_rounded, 'theme_share'),
        item(
          'delete',
          Icons.delete_outline_rounded,
          'theme_delete',
          color: c.error,
        ),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'edit':
        await edit(context, spec);
      case 'duplicate':
        await duplicate(spec);
      case 'share':
        await share(context, spec);
      case 'delete':
        await delete(context, spec);
    }
  }
}

/// Owns its controller: disposing it after `showDialog` returns races the exit animation.
class _ImportDialog extends StatefulWidget {
  final String prefill;

  const _ImportDialog({required this.prefill});

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  late final TextEditingController _field = TextEditingController(
    text: widget.prefill,
  );

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return AlertDialog(
      title: Text(l10n.translate('theme_import').toUpperCase()),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _field,
          autofocus: widget.prefill.isEmpty,
          minLines: 2,
          maxLines: 4,
          style: AppTypography.sans(color: context.colors.text, fontSize: 13),
          decoration: InputDecoration(
            hintText: l10n.translate('theme_import_hint'),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: context.colors.textMuted,
          ),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _field.text),
          child: Text(l10n.translate('theme_import')),
        ),
      ],
    );
  }
}
