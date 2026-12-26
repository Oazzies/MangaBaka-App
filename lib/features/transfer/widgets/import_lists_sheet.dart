import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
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
  final TextEditingController _name = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final List<String> _names = [
    ...widget.review.account.lists.values,
    for (final name in widget.review.lists)
      if (widget.review.account.listNamed(name) == null) name,
  ];

  ImportReview get _review => widget.review;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) widget.drawer?.expand();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  static bool _same(String a, String b) =>
      AccountSnapshot.listKey(a) == AccountSnapshot.listKey(b);

  bool _isOn(String name) => _review.lists.any((n) => _same(n, name));

  void _toggle(String name) => _review.lists = _isOn(name)
      ? [
          for (final n in _review.lists)
            if (!_same(n, name)) n,
        ]
      : [..._review.lists, name];

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final known = _names.where((n) => _same(n, name)).firstOrNull;
    if (known == null) setState(() => _names.insert(0, name));
    if (!_isOn(name)) _toggle(known ?? name);
    _name.clear();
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
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    );
    return TextField(
      key: const ValueKey('import_lists_new'),
      controller: _name,
      focusNode: _focus,
      maxLength: LibraryListRules.nameMax,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _add(),
      style: AppTypography.sans(color: c.text, fontSize: 14.5),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: TransferLabels.tr('lists_new'),
        hintStyle: AppTypography.sans(color: c.textMuted, fontSize: 14.5),
        filled: true,
        fillColor: c.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        suffixIcon: IconButton(
          key: const ValueKey('import_lists_add'),
          tooltip: TransferLabels.tr('lists_create'),
          icon: Icon(Icons.add_rounded, color: c.accent),
          onPressed: _add,
        ),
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
