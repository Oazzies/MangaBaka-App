import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/editor_field_style.dart';

/// One config field, drawn from its schema kind.
class ConfigFieldInput extends StatefulWidget {
  final ConfigField field;
  final Object? value;
  final FieldProblem? problem;
  final ValueChanged<Object?> onChanged;

  /// Choices for an id field the app can list, such as your stacks for `stack_id`.
  final List<(int, String)>? idChoices;

  const ConfigFieldInput({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.problem,
    this.idChoices,
  });

  @override
  State<ConfigFieldInput> createState() => _ConfigFieldInputState();
}

class _ConfigFieldInputState extends State<ConfigFieldInput> {
  late final TextEditingController _text = TextEditingController(
    text: _initialText(),
  );

  String _initialText() => switch (widget.value) {
    null => '',
    final List l => l.join(', '),
    final v => '$v',
  };

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _option(String value) {
    final l10n = LocalizationService();
    return switch (widget.field.name) {
      'state' || 'state_not' => l10n.translateOr(value, value),
      'type' || 'type_not' => l10n.translateOr('type_$value', value),
      'sort_by' => l10n.translateOr('profile_row_$value', value),
      final name => l10n.translateOr('profile_field_${name}_$value', value),
    };
  }

  List<Object> _parseList(String text) => [
    for (final part in text.split(','))
      if (part.trim().isNotEmpty)
        widget.field.integerItems
            ? (int.tryParse(part.trim()) ?? part.trim())
            : part.trim(),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final f = widget.field;
    final error = switch (widget.problem) {
      final p? => p.args.entries.fold(
        l10n.translate(p.key),
        (s, e) => s.replaceAll(e.key, e.value),
      ),
      null => null,
    };
    final label = l10n.translateOr('profile_field_${f.name}', f.name);
    final input = switch (f.kind) {
      ConfigFieldKind.text || ConfigFieldKind.markdown => TextField(
        controller: _text,
        maxLength: f.maxLength,
        minLines: f.kind == ConfigFieldKind.markdown ? 4 : 1,
        maxLines: f.kind == ConfigFieldKind.markdown ? 10 : 1,
        style: AppTypography.sans(color: context.colors.text, fontSize: 14),
        decoration: editorInputDecoration(context, error: error),
        onChanged: widget.onChanged,
      ),
      ConfigFieldKind.integer when widget.idChoices != null => MbDropdown<int?>(
        label: label,
        icon: Icons.layers_rounded,
        value: widget.value is int ? widget.value as int : null,
        options: [
          (null, l10n.translate('profile_edit_stack_none')),
          for (final (id, title) in widget.idChoices!) (id, title),
        ],
        onChanged: widget.onChanged,
      ),
      ConfigFieldKind.integer => TextField(
        controller: _text,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppTypography.sans(color: context.colors.text, fontSize: 14),
        decoration: editorInputDecoration(
          context,
          hint: f.defaultValue?.toString(),
          error: error,
        ),
        onChanged: (v) => widget.onChanged(int.tryParse(v)),
      ),
      ConfigFieldKind.choice => MbDropdown<String>(
        label: label,
        icon: Icons.tune_rounded,
        value: switch (widget.value ?? f.defaultValue) {
          final String v when f.options.contains(v) => v,
          _ => f.options.first,
        },
        options: [for (final o in f.options) (o, _option(o))],
        onChanged: widget.onChanged,
      ),
      ConfigFieldKind.boolean => SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: widget.value is bool
            ? widget.value as bool
            : f.defaultValue == true,
        activeTrackColor: context.colors.accent,
        title: Text(
          label,
          style: AppTypography.sans(
            color: context.colors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        onChanged: widget.onChanged,
      ),
      ConfigFieldKind.multiChoice => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in f.options)
            MbPill(
              label: _option(o),
              selected: _selected.contains(o),
              onTap: () => widget.onChanged([
                for (final s in f.options)
                  if (s == o ? !_selected.contains(o) : _selected.contains(s))
                    s,
              ]),
            ),
        ],
      ),
      ConfigFieldKind.freeList => TextField(
        controller: _text,
        style: AppTypography.sans(color: context.colors.text, fontSize: 14),
        decoration: editorInputDecoration(
          context,
          hint: l10n.translate('profile_edit_values_hint'),
          error: error,
        ),
        onChanged: (v) => widget.onChanged(_parseList(v)),
      ),
      ConfigFieldKind.unknown => SelectableText(
        jsonEncode(widget.value),
        style: AppTypography.sans(
          color: context.colors.textMuted,
          fontSize: 13,
        ),
      ),
    };
    final dropdown =
        f.kind == ConfigFieldKind.choice ||
        (f.kind == ConfigFieldKind.integer && widget.idChoices != null);
    final labelled = f.kind != ConfigFieldKind.boolean && !dropdown;
    final inlineError =
        error != null && (f.kind == ConfigFieldKind.multiChoice || dropdown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (labelled) EditorFieldLabel(label) else const SizedBox(height: 18),
        input,
        if (inlineError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: AppTypography.sans(
                color: context.colors.error,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }

  List<Object?> get _selected =>
      widget.value is List ? widget.value as List : const [];
}
