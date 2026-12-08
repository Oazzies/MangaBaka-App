import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/widgets/no_tap_flash.dart';

/// The lists to put the selection on and take it off, or null when dismissed or unchanged.
Future<BulkUpdateLists?> showBulkListsSheet(
  BuildContext context, {
  required LibraryListsController lists,
  required Set<String> seriesIds,
}) => showAdaptiveSheet<BulkUpdateLists>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: context.colors.surface,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (sheet) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(sheet).height * 0.75,
    ),
    child: SafeArea(
      child: BulkListsChoice(lists: lists, seriesIds: seriesIds),
    ),
  ),
);

/// Each list starts at all (checked), some (dash) or none of the selection on it; a tap cycles.
class BulkListsChoice extends StatefulWidget {
  final LibraryListsController lists;
  final Set<String> seriesIds;

  const BulkListsChoice({
    super.key,
    required this.lists,
    required this.seriesIds,
  });

  @override
  State<BulkListsChoice> createState() => _BulkListsChoiceState();
}

class _BulkListsChoiceState extends State<BulkListsChoice> {
  final LocalizationService _l10n = LocalizationService();
  final Map<int, bool?> _picked = {};

  bool? _initial(int listId) {
    final on = widget.lists
        .entriesOn(listId)
        .where((e) => widget.seriesIds.contains(e.series.id))
        .length;
    if (on == 0) return false;
    return on >= widget.seriesIds.length ? true : null;
  }

  bool? _value(int listId) =>
      _picked.containsKey(listId) ? _picked[listId] : _initial(listId);

  void _cycle(int listId) {
    final initial = _initial(listId);
    final next = switch (_value(listId)) {
      null => true,
      true => false,
      false => initial == null ? null : true,
    };
    setState(() {
      if (next == initial) {
        _picked.remove(listId);
      } else {
        _picked[listId] = next;
      }
    });
  }

  BulkUpdateLists get _change => BulkUpdateLists(
    add: [
      for (final e in _picked.entries)
        if (e.value == true) e.key,
    ],
    remove: [
      for (final e in _picked.entries)
        if (e.value == false) e.key,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: widget.lists,
      builder: (context, _) {
        final all = [
          ...widget.lists.all,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _l10n.translate('lists').toUpperCase(),
                style: AppTypography.display(color: c.text, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Flexible(child: _body(context, all)),
              const SizedBox(height: 12),
              MbPrimaryButton(
                key: const ValueKey('bulk_lists_apply'),
                label: _l10n.translate('apply'),
                icon: Icons.check_rounded,
                onPressed: _picked.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(_change),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, List<LibraryList> all) {
    final c = context.colors;
    if (!widget.lists.isLoaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: MbSpinner()),
      );
    }
    if (all.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          _l10n.translate('lists_empty'),
          textAlign: TextAlign.center,
          style: AppTypography.sans(color: c.textMuted, fontSize: 14),
        ),
      );
    }
    return NoTapFlash(
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (final list in all)
              ListTile(
                key: ValueKey('bulk_list_${list.id}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                onTap: () => _cycle(list.id),
                leading: Icon(
                  list.isPrivate
                      ? Icons.lock_rounded
                      : Icons.format_list_bulleted_rounded,
                  color: _value(list.id) == false ? c.textMuted : c.accent,
                ),
                title: Text(
                  list.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: c.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Checkbox(
                  tristate: true,
                  value: _value(list.id),
                  onChanged: (_) => _cycle(list.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
