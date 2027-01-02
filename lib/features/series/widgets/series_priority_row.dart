import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';

class SeriesPriorityRow extends StatefulWidget {
  final ReadingPriority priority;
  final Color color;
  final Color onColor;
  final Future<bool> Function(ReadingPriority) onChanged;

  const SeriesPriorityRow({
    super.key,
    required this.priority,
    required this.color,
    required this.onColor,
    required this.onChanged,
  });

  @override
  State<SeriesPriorityRow> createState() => _SeriesPriorityRowState();
}

class _SeriesPriorityRowState extends State<SeriesPriorityRow> {
  /// Shown before the entry holds it: a tap back to the earlier level has to count as a change.
  ReadingPriority? _tapped;
  int _saving = 0;
  bool _changedSinceTap = false;

  ReadingPriority get _shown => _tapped ?? widget.priority;

  @override
  void didUpdateWidget(SeriesPriorityRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.priority == oldWidget.priority) return;
    _changedSinceTap = true;
    if (_saving == 0) _tapped = null;
  }

  Future<void> _select(ReadingPriority level) async {
    // A save of the same level would still move the series up in Recently Updated.
    if (level == _shown) return;
    _changedSinceTap = false;
    setState(() => _tapped = level);
    _saving++;
    final saved = await widget.onChanged(level);
    _saving--;
    if (_saving > 0 || !mounted) return;
    // Until the entry changed it still holds the earlier level, which would flash by.
    if (saved && !_changedSinceTap) return;
    setState(() => _tapped = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.translate('priority').toUpperCase(),
          style: AppTypography.displayLabel(
            color: context.colors.textMuted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Table(
          // Equal widths, until a label needs more than its third.
          defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
          columnWidths: const {1: FixedColumnWidth(8), 3: FixedColumnWidth(8)},
          children: [
            TableRow(
              children: [
                for (final level in ReadingPriority.values) ...[
                  if (level.index > 0) const SizedBox.shrink(),
                  MbPill(
                    key: ValueKey('priority_${level.name}'),
                    label: l10n.translate(level.labelKey),
                    selected: level == _shown,
                    color: widget.color,
                    onColor: widget.onColor,
                    expand: true,
                    onTap: () => _select(level),
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
