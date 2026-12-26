import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_form.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Which lists the imported series go on. A name that doesn't exist yet becomes a new list.
Future<void> showImportLists(BuildContext context, ImportReview review) =>
    prefersDialogSheet(context)
    ? showAdaptiveSheet<void>(
        context: context,
        builder: (_) => ImportListsSheet(review: review),
      )
    : showMbHalfDrawer<void>(
        context: context,
        builder: (_, drawer) =>
            ImportListsSheet(review: review, drawer: drawer),
      );

class ImportListsSheet extends StatefulWidget {
  final ImportReview review;
  final MbHalfDrawer? drawer;

  const ImportListsSheet({super.key, required this.review, this.drawer});

  @override
  State<ImportListsSheet> createState() => _ImportListsSheetState();
}

class _ImportListsSheetState extends State<ImportListsSheet> {
  late final List<String> _names = [
    ...widget.review.account.lists.values,
    for (final name in widget.review.lists)
      if (widget.review.account.listNamed(name) == null) name,
  ];

  ImportReview get _review => widget.review;

  static bool _same(String a, String b) =>
      AccountSnapshot.listKey(a) == AccountSnapshot.listKey(b);

  bool _isOn(String name) => _review.lists.any((n) => _same(n, name));

  void _toggle(String name) => _review.lists = _isOn(name)
      ? [
          for (final n in _review.lists)
            if (!_same(n, name)) n,
        ]
      : [..._review.lists, name];

  /// The list itself is only made once the import starts.
  String? _add(String raw, bool isPrivate) {
    final error = LibraryListRules.validate(raw, const []);
    if (error != null) return error;
    final name = LibraryListRules.normalize(raw);
    final known = _names.where((n) => _same(n, name)).firstOrNull;
    if (known == null) setState(() => _names.insert(0, name));
    final key = AccountSnapshot.listKey(name);
    isPrivate ? _review.publicLists.remove(key) : _review.publicLists.add(key);
    if (!_isOn(name)) _toggle(known ?? name);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: _review,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Text(
              TransferLabels.tr('lists_series_placeholder').toUpperCase(),
              style: AppTypography.display(color: c.text, fontSize: 18),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: _newList(context),
          ),
          Flexible(
            fit: widget.drawer == null ? FlexFit.loose : FlexFit.tight,
            child: ListView(
              controller: widget.drawer?.scroll,
              shrinkWrap: widget.drawer == null,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                if (_review.hasFileLists)
                  _row(
                    key: 'file',
                    title: TransferLabels.tr('transfer_lists_from_file'),
                    on: _review.useFileLists,
                    onTap: () => _review.useFileLists = !_review.useFileLists,
                  ),
                for (final name in _names)
                  _row(
                    key: name,
                    title: name,
                    on: _isOn(name),
                    onTap: () => _toggle(name),
                  ),
                if (_review.setsLists)
                  SwitchListTile(
                    key: const ValueKey('import_lists_replace'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    value: _review.replaceLists,
                    onChanged: (v) => _review.replaceLists = v,
                    title: Text(
                      TransferLabels.tr('transfer_lists_replace'),
                      style: AppTypography.sans(color: c.text, fontSize: 14.5),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: MbPrimaryButton(
                label: TransferLabels.tr('done'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _newList(BuildContext context) {
    final c = context.colors;
    return OutlinedButton.icon(
      key: const ValueKey('import_lists_new'),
      onPressed: () => showLibraryListForm(
        context,
        onSubmit: (name, isPrivate) async => _add(name, isPrivate),
      ),
      icon: const Icon(Icons.add_rounded),
      label: Text(TransferLabels.tr('lists_new')),
      style: OutlinedButton.styleFrom(
        foregroundColor: c.accent,
        side: BorderSide(color: c.accent.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _row({
    required String key,
    required String title,
    required bool on,
    required VoidCallback onTap,
  }) => ListTile(
    key: ValueKey('import_list_$key'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.sans(
        color: context.colors.text,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
    trailing: PickMark(on: on, offIcon: Icons.circle_outlined),
    onTap: onTap,
  );
}
