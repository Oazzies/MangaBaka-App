import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// The small display-caps heading above a field, as the stack editor draws it.
class EditorFieldLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const EditorFieldLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 18),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: AppTypography.display(
              color: context.colors.textMuted,
              fontSize: 12,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

// Every state border is set here so the app's pill input theme does not win.
InputDecoration editorInputDecoration(
  BuildContext context, {
  String? hint,
  String? error,
}) {
  final c = context.colors;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.sans(color: c.textMuted, fontSize: 13.5),
    errorText: error,
    errorMaxLines: 3,
    filled: true,
    fillColor: c.surfaceRaised,
    contentPadding: const EdgeInsets.all(14),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: c.accent, width: 1.5),
    ),
    errorBorder: border.copyWith(borderSide: BorderSide(color: c.error)),
    focusedErrorBorder: border.copyWith(
      borderSide: BorderSide(color: c.error, width: 1.5),
    ),
  );
}
