import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/constants/status_icons.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/models/library_tab_order.dart';

Future<void> showLibraryTabOrderSheet(BuildContext context) =>
    showAdaptiveSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      constraints: const BoxConstraints(maxWidth: 480),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppConstants.largeRadius),
        ),
      ),
      builder: (_) => const _LibraryTabOrderSheet(),
    );

/// Every move is stored as it is made.
class _LibraryTabOrderSheet extends StatelessWidget {
  const _LibraryTabOrderSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: ListenableBuilder(
        listenable: SettingsManager(),
        builder: (context, _) {
          final order = LibraryTabOrder.stored;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, order),
              const SizedBox(height: 8),
              Flexible(child: _list(order)),
              const SizedBox(height: 12),
              MbPrimaryButton(
                label: LocalizationService().translate('done'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _header(BuildContext context, List<LibraryTabDefinition> order) {
    final l10n = LocalizationService();
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.translate('library_tab_order').toUpperCase(),
            style: AppTypography.display(
              color: context.colors.text,
              fontSize: 18,
            ),
          ),
        ),
        TextButton(
          onPressed: LibraryTabOrder.isInitial(order)
              ? null
              : () => LibraryTabOrder.store(LibraryTabOrder.initial),
          child: Text(l10n.translate('reset')),
        ),
      ],
    );
  }

  Widget _list(List<LibraryTabDefinition> order) => ReorderableListView.builder(
    // responsive-ok: seven rows in a sheet of a fixed width
    shrinkWrap: true,
    buildDefaultDragHandles: false,
    itemCount: order.length,
    onReorderItem: (from, to) =>
        LibraryTabOrder.store(LibraryTabOrder.moved(order, from, to)),
    itemBuilder: (context, i) =>
        _TabRow(key: ValueKey(order[i].key), index: i, status: order[i].key),
  );
}

class _TabRow extends StatelessWidget {
  final int index;
  final String status;

  const _TabRow({super.key, required this.index, required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = LocalizationService();
    return Material(
      color: colors.surface,
      child: Row(
        children: [
          Icon(
            StatusIcons.forState(status),
            size: 20,
            color: colors.forState(status),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              l10n.translate(status),
              style: AppTypography.sans(
                color: colors.text,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ReorderableDragStartListener(
            index: index,
            child: Tooltip(
              message: l10n.translate('profile_edit_reorder'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  color: colors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
