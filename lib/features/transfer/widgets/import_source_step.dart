import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/transfer/models/import_source.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// What a source needs first: a user name, or its export file.
class ImportSourceStep extends StatefulWidget {
  final ImportSource source;
  final bool busy;
  final ValueChanged<String> onUser;
  final VoidCallback onPickFile;
  final VoidCallback onOpenPage;

  const ImportSourceStep({
    super.key,
    required this.source,
    required this.busy,
    required this.onUser,
    required this.onPickFile,
    required this.onOpenPage,
  });

  @override
  State<ImportSourceStep> createState() => _ImportSourceStepState();
}

class _ImportSourceStepState extends State<ImportSourceStep> {
  final TextEditingController _user = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.busy || _user.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    widget.onUser(_user.text);
  }

  @override
  Widget build(BuildContext context) =>
      widget.source.profile != null ? _userField(context) : _fileButtons();

  Widget _userField(BuildContext context) {
    final c = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      borderSide: BorderSide.none,
    );
    return TextField(
      key: const ValueKey('transfer_user'),
      controller: _user,
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.go,
      onSubmitted: (_) => _submit(),
      style: AppTypography.sans(color: c.text, fontSize: 15),
      decoration: InputDecoration(
        hintText: TransferLabels.tr('transfer_username', {
          'site': widget.source.siteName!,
        }),
        hintStyle: AppTypography.sans(color: c.textMuted, fontSize: 15),
        filled: true,
        fillColor: c.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        suffixIcon: Padding(
          padding: const EdgeInsets.all(5),
          child: widget.busy
              ? const SizedBox(
                  width: 38,
                  child: Center(child: MbSpinner(size: 20, strokeWidth: 2)),
                )
              : IconButton.filled(
                  key: const ValueKey('transfer_user_go'),
                  tooltip: TransferLabels.tr('import_fetch'),
                  style: IconButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                  onPressed: _submit,
                ),
        ),
      ),
    );
  }

  Widget _fileButtons() => Row(
    children: [
      Expanded(
        child: MbSecondaryButton(
          icon: Icons.open_in_new_rounded,
          label: TransferLabels.tr('transfer_get_file'),
          onPressed: widget.onOpenPage,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: MbPrimaryButton(
          key: const ValueKey('transfer_pick_file'),
          icon: Icons.folder_open_rounded,
          label: TransferLabels.tr('transfer_pick_file'),
          busy: widget.busy,
          onPressed: widget.onPickFile,
        ),
      ),
    ],
  );
}
