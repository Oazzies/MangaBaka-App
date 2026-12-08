import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/widgets/selection/bulk_lists_sheet.dart';
import 'package:mangabaka_app/features/library/widgets/selection/bulk_status_sheet.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_dialogs.dart';
import 'package:mangabaka_app/features/lists/widgets/list_action_menu.dart';
import 'package:mangabaka_app/features/lists/widgets/lists_selection_bar.dart';

/// The bulk changes on a selection: status, lists, visibility and removal from the library.
class LibraryBulkActions {
  final LibrarySelectionController selection;
  final LibraryListsController lists;

  const LibraryBulkActions({required this.selection, required this.lists});

  static LocalizationService get _l10n => LocalizationService();

  List<SelectionAction> actions(BuildContext context) {
    final enabled = selection.canBulk && selection.count > 0;
    VoidCallback? on(Future<void> Function(BuildContext) run) =>
        enabled ? () => run(context) : null;
    return [
      SelectionAction(
        icon: Icons.bookmark_rounded,
        label: _l10n.translate('status'),
        onPressed: on(changeStatus),
      ),
      SelectionAction(
        icon: Icons.format_list_bulleted_rounded,
        label: _l10n.translate('lists'),
        onPressed: on(editLists),
      ),
      SelectionAction(
        icon: Icons.visibility_rounded,
        label: _l10n.translate('bulk_visibility'),
        onPressed: on(changeVisibility),
      ),
      SelectionAction(
        icon: Icons.delete_outline_rounded,
        label: _l10n.translate('delete_from_library'),
        destructive: true,
        onPressed: on(remove),
      ),
    ];
  }

  Future<void> changeStatus(BuildContext context) async {
    final change = await showBulkStatusSheet(context);
    if (change != null && context.mounted) await _run(context, change);
  }

  Future<void> editLists(BuildContext context) async {
    final change = await showBulkListsSheet(
      context,
      lists: lists,
      seriesIds: selection.selected,
    );
    if (change != null && context.mounted) await _run(context, change);
  }

  Future<void> changeVisibility(BuildContext context) => showListActionMenu(
    context,
    anchor: null,
    title: _l10n.translate('bulk_visibility'),
    items: [
      ListMenuItem(
        value: true,
        label: _l10n.translate('lists_make_private'),
        icon: Icons.lock_rounded,
      ),
      ListMenuItem(
        value: false,
        label: _l10n.translate('lists_make_public'),
        icon: Icons.public_rounded,
      ),
    ],
    onSelected: (isPrivate) {
      if (context.mounted) {
        _run(context, BulkSetVisibility(isPrivate: isPrivate));
      }
    },
  );

  Future<void> remove(BuildContext context) async {
    final count = '${selection.count}';
    final ok = await confirmListAction(
      context,
      title: _l10n.translate('bulk_delete_title').replaceAll('{count}', count),
      body: _l10n.translate('bulk_delete_body'),
      confirmLabel: _l10n.translate('bulk_delete_confirm'),
    );
    if (ok && context.mounted) await _run(context, const BulkDelete());
  }

  Future<void> _run(BuildContext context, LibraryBulkChange change) async {
    final result = await selection.apply(change);
    if (result == null || !context.mounted) return;
    final problem = result.problemKey;
    final message = problem == null
        ? _done(change).replaceAll('{count}', '${result.succeeded}')
        : _l10n
              .translate(problem)
              .replaceAll('{done}', '${result.succeeded}')
              .replaceAll('{total}', '${result.total}');
    AppSnackBar.show(context, message, isError: problem != null);
  }

  static String _done(LibraryBulkChange change) => switch (change) {
    BulkSetState(:final state) =>
      _l10n
          .translate('bulk_status_done')
          .replaceAll('{status}', _l10n.translate(state)),
    BulkUpdateLists() => _l10n.translate('bulk_lists_done'),
    BulkSetVisibility(isPrivate: true) => _l10n.translate('bulk_made_private'),
    BulkSetVisibility() => _l10n.translate('bulk_made_public'),
    BulkDelete() => _l10n.translate('bulk_deleted'),
  };
}
