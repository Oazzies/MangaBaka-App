import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_shell.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_unfold.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

/// The app bar of a full section view. Its search button opens a field over the whole bar.
class SectionSearchAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final double titleSize;
  final bool searching;
  final VoidCallback onSearch;

  /// The search field, which carries the way back out.
  final Widget field;

  final List<Widget> actions;

  /// Kept free at the end of the bar, for the desktop window controls.
  final double clearance;

  static const double _maxFieldWidth = 800;

  const SectionSearchAppBar({
    super.key,
    required this.title,
    required this.searching,
    required this.onSearch,
    required this.field,
    this.actions = const [],
    this.titleSize = 17,
    this.clearance = 4,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final text = context.colors.text;
    if (searching) {
      return AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        titleSpacing: 12,
        title: Padding(
          padding: EdgeInsets.only(right: clearance - 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxFieldWidth),
            child: SearchUnfold(fades: true, child: field),
          ),
        ),
      );
    }
    return AppBar(
      centerTitle: true,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_rounded, color: text),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: Text(
        title.toUpperCase(),
        overflow: TextOverflow.ellipsis,
        style: AppTypography.display(color: text, fontSize: titleSize),
      ),
      actions: [
        ...actions,
        IconButton(
          key: const ValueKey('section_search'),
          tooltip: LocalizationService().translate('search'),
          icon: Icon(Icons.search, color: text),
          onPressed: onSearch,
        ),
        SizedBox(width: clearance),
      ],
    );
  }
}

/// The search field of a section, looking like Browse's and Library's but without suggestions.
class SectionSearchField extends StatelessWidget {
  final FocusNode focusNode;
  final GhostTextEditingController? controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Null shows no way back, for a field that is always there and not in use.
  final VoidCallback? onExit;
  final VoidCallback? onFilterTap;
  final bool filtersActive;
  final String? hint;

  const SectionSearchField({
    super.key,
    required this.focusNode,
    required this.onChanged,
    required this.onExit,
    this.filtersActive = false,
    this.controller,
    this.onSubmitted,
    this.onFilterTap,
    this.hint,
  });

  @override
  Widget build(BuildContext context) => SearchBarShell(
    focusNode: focusNode,
    controller: controller,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    onBackTap: onExit,
    onFilterTapOverride: onFilterTap,
    showFilterButton: onFilterTap != null,
    filtersActive: filtersActive,
    hint: hint,
    requestSuggestions: (_, _) {},
    suggestionsEnabled: _noSuggestions,
  );

  static bool _noSuggestions() => false;
}

/// Lets the system back gesture and Ctrl+F leave and enter search before they act elsewhere.
class SectionSearchScope extends StatelessWidget {
  final bool searching;
  final VoidCallback onSearch;
  final VoidCallback onExit;
  final Widget child;

  const SectionSearchScope({
    super.key,
    required this.searching,
    required this.onSearch,
    required this.onExit,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !searching,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onExit();
    },
    child: Actions(
      actions: <Type, Action<Intent>>{
        SearchIntent: CallbackAction<SearchIntent>(
          onInvoke: (_) {
            onSearch();
            return null;
          },
        ),
      },
      child: Focus(autofocus: true, child: child),
    ),
  );
}
