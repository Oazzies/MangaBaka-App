import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';

Future<void> showWaitingEditsSheet(BuildContext context, WaitingEdits edits) =>
    showAdaptiveSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.75,
        ),
        child: SafeArea(child: WaitingEditsList(edits: edits)),
      ),
    );

/// Closes its sheet once everything is sent.
class WaitingEditsList extends StatefulWidget {
  final WaitingEdits edits;

  const WaitingEditsList({super.key, required this.edits});

  @override
  State<WaitingEditsList> createState() => _WaitingEditsListState();
}

class _WaitingEditsListState extends State<WaitingEditsList> {
  final LocalizationService _l10n = LocalizationService();

  /// Kept on screen while the sheet closes.
  late List<WaitingEdit> _shown = widget.edits.list.value;
  bool _isSending = false;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    widget.edits.list.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.edits.list.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final waiting = widget.edits.list.value;
    if (waiting.isNotEmpty) {
      setState(() => _shown = waiting);
    } else if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _send() async {
    setState(() {
      _isSending = true;
      _hasFailed = false;
    });
    await widget.edits.sendNow();
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _hasFailed = widget.edits.list.value.isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        prefersDialogSheet(context) ? 20 : 8,
        8,
        16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              _l10n.translate('waiting_edits_title').toUpperCase(),
              style: AppTypography.display(color: c.text, fontSize: 18),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final edit in _shown)
                    SeriesPickRow(
                      key: ValueKey('waiting_edit_${edit.series.id}'),
                      series: edit.series,
                      meta: describeEdits(edit.values, _l10n),
                      trailing: const SizedBox.shrink(),
                      onTap: null,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Visibility(
            visible: _hasFailed,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Semantics(
              liveRegion: true,
              child: Text(
                _l10n.translate('waiting_edits_not_sent'),
                textAlign: TextAlign.center,
                style: AppTypography.sans(color: c.error, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: MbPrimaryButton(
              key: const ValueKey('waiting_edits_send'),
              label: _l10n.translate('waiting_edits_send'),
              busy: _isSending,
              onPressed: _send,
            ),
          ),
        ],
      ),
    );
  }
}

String describeEdits(EntryValues values, LocalizationService l10n) => [
  for (final field in EntryEdit.values)
    if (values.containsKey(field))
      switch (field) {
        EntryEdit.state => l10n.translate('${values[field]}'),
        EntryEdit.chapter =>
          '${l10n.translate('chapters')} ${values[field] ?? 0}',
        EntryEdit.volume =>
          '${l10n.translate('volumes')} ${values[field] ?? 0}',
        EntryEdit.rating => switch (values[field]) {
          null => l10n.translate('rating_unrated'),
          final rating => '${l10n.translate('rating')} $rating',
        },
        EntryEdit.priority =>
          '${l10n.translate('priority')} '
              '${l10n.translate(ReadingPriority.of(ReadingPriority.parse(values[field])).labelKey)}',
        EntryEdit.note => l10n.translate('notes'),
        EntryEdit.removal => '',
      },
].join(' · ');
