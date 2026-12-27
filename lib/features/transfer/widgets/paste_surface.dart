import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Typed or pasted titles. The corner button pastes while it is empty and clears it after that.
class PasteSurface extends StatefulWidget {
  final TextEditingController controller;
  final bool busy;

  /// Null reads the format off the text.
  final void Function(String text, ImportFormat? format) onContinue;

  const PasteSurface({
    super.key,
    required this.controller,
    required this.busy,
    required this.onContinue,
  });

  @override
  State<PasteSurface> createState() => _PasteSurfaceState();
}

class _PasteSurfaceState extends State<PasteSurface> {
  ImportFormat? _format;

  bool get _isEmpty => widget.controller.text.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() => setState(() {});

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.trim().isEmpty || !mounted) return;
    widget.controller.text = text;
  }

  void _clear() {
    widget.controller.clear();
    _format = null;
  }

  void _continue() {
    FocusScope.of(context).unfocus();
    widget.onContinue(widget.controller.text, _format);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const border = OutlineInputBorder(borderSide: BorderSide.none);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              TextField(
                key: const ValueKey('transfer_paste'),
                controller: widget.controller,
                minLines: 5,
                maxLines: 10,
                style: AppTypography.sans(color: c.text, height: 1.4),
                decoration: InputDecoration(
                  hintText: TransferLabels.tr('import_paste_hint'),
                  hintStyle: AppTypography.sans(
                    color: c.textMuted.withValues(alpha: 0.6),
                    height: 1.4,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.fromLTRB(18, 18, 56, 14),
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border,
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: _corner(),
                ),
              ),
            ],
          ),
          MbReveal(child: _isEmpty ? null : _actions(context)),
        ],
      ),
    );
  }

  Widget _corner() {
    final c = context.colors;
    return _isEmpty
        ? IconButton(
            key: const ValueKey('transfer_paste_button'),
            tooltip: TransferLabels.tr('import_paste_clipboard'),
            icon: Icon(Icons.content_paste_rounded, color: c.accent),
            onPressed: _paste,
          )
        : IconButton(
            key: const ValueKey('transfer_clear_button'),
            tooltip: TransferLabels.tr('clear'),
            icon: Icon(Icons.close_rounded, color: c.textMuted),
            onPressed: _clear,
          );
  }

  Widget _actions(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: MbDropdown<ImportFormat?>(
                label: TransferLabels.tr('import_format'),
                icon: Icons.notes_rounded,
                value: _format,
                options: [
                  (null, TransferLabels.tr('import_format_auto')),
                  (
                    ImportFormat.plain,
                    TransferLabels.tr('import_format_plain'),
                  ),
                  (ImportFormat.table, TransferLabels.tr('import_format_csv')),
                ],
                onChanged: (f) => setState(() => _format = f),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const ValueKey('transfer_paste_go'),
            tooltip: TransferLabels.tr('import_match'),
            style: IconButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
            ),
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: widget.busy ? null : _continue,
          ),
        ],
      ),
    );
  }
}
