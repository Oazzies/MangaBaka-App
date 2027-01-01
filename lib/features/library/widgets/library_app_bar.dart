import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/widgets/library_content_width.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_row.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_button.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';

/// Above the tabs, the search field takes the title's place in landscape, so the entries keep their
/// height. Opened from its icon it takes the whole bar.
class LibraryAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isLandscape;
  final SearchBarPosition searchPosition;

  /// Null while the field is behind its icon or at the bottom.
  final Widget? search;
  final VoidCallback onOpenSearch;

  /// Leaves the title row out, for a screen too short to show it beside the keyboard.
  final bool tabsOnly;

  /// Null while signed out: lists live on the account.
  final VoidCallback? onOpenLists;
  final VoidCallback onOpenTransfer;

  /// Null while signed out.
  final WaitingEdits? waitingEdits;

  final PreferredSizeWidget tabs;

  static const double _maxSearchWidth = 800;
  static const double _searchHeight = 60;

  const LibraryAppBar({
    super.key,
    required this.isLandscape,
    required this.searchPosition,
    required this.search,
    required this.onOpenSearch,
    this.tabsOnly = false,
    required this.onOpenLists,
    required this.onOpenTransfer,
    required this.waitingEdits,
    required this.tabs,
  });

  bool get _isTop => searchPosition == SearchBarPosition.top;
  bool get _hasSearchRow => _isTop && !isLandscape;

  double get _bottomHeight =>
      tabs.preferredSize.height + (_hasSearchRow ? _searchHeight : 0);

  @override
  Size get preferredSize =>
      Size.fromHeight((tabsOnly ? 0 : kToolbarHeight) + _bottomHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final settings = SettingsManager();
    final style = settings.resolvedLibraryListStyle;
    final search = this.search;
    final waitingEdits = this.waitingEdits;

    if (tabsOnly) {
      return AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 0,
        bottom: _bottom(),
      );
    }
    if (search != null && !_isTop) {
      return AppBar(
        // The field has its own back button, which also clears the search.
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        title: LibrarySearchRow(
          search: search,
          safeArea: MediaQuery.paddingOf(context),
        ),
        bottom: _bottom(),
      );
    }

    final leading = _leading(context, l10n);
    return AppBar(
      centerTitle: true,
      automaticallyImplyLeading: false,
      leadingWidth: leading.length > 1
          ? 2 * kMinInteractiveDimension + LibraryContentWidth.margin
          : null,
      leading: leading.isEmpty
          ? null
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: leading,
            ),
      title: isLandscape && search != null
          ? ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxSearchWidth),
              child: search,
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                l10n.translate('library').toUpperCase(),
                style: AppTypography.display(
                  color: context.colors.text,
                  fontSize: 20,
                ),
              ),
            ),
      actions: [
        if (waitingEdits != null) WaitingEditsButton(edits: waitingEdits),
        if (isLandscape)
          WidgetUtils.tooltip(
            message: l10n.translate('toggle_layout'),
            child: IconButton(
              icon: Icon(style.icon, color: context.colors.text),
              onPressed: () => _cycleStyle(settings, style),
            ),
          ),
        WidgetUtils.tooltip(
          message: l10n.translate('import_export_title'),
          child: IconButton(
            key: const ValueKey('library_open_transfer'),
            icon: const Icon(Icons.import_export_rounded),
            onPressed: onOpenTransfer,
          ),
        ),
        const SettingsAppBarButton(),
        const SizedBox(width: 4),
      ],
      bottom: _bottom(),
    );
  }

  /// The same tree in every state, or the tab strip would lose its place.
  PreferredSizeWidget _bottom() {
    final search = this.search;
    return PreferredSize(
      preferredSize: Size.fromHeight(_bottomHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hasSearchRow && search != null)
            Container(
              height: _searchHeight,
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              alignment: Alignment.center,
              child: LibrarySearchRow(search: search),
            ),
          tabs,
        ],
      ),
    );
  }

  List<Widget> _leading(BuildContext context, LocalizationService l10n) => [
    if (searchPosition == SearchBarPosition.icon)
      WidgetUtils.tooltip(
        message: l10n.translate('search'),
        child: IconButton(
          key: const ValueKey('library_open_search'),
          icon: Icon(Icons.search, color: context.colors.text),
          onPressed: onOpenSearch,
        ),
      ),
    if (onOpenLists != null)
      WidgetUtils.tooltip(
        message: l10n.translate('lists'),
        child: IconButton(
          key: const ValueKey('library_open_lists'),
          icon: Icon(
            Icons.format_list_bulleted_rounded,
            color: context.colors.text,
          ),
          onPressed: onOpenLists,
        ),
      ),
  ];

  void _cycleStyle(SettingsManager settings, AppListStyle current) {
    final next = current.next;
    if (settings.separateListStyles) {
      settings.setLibraryListStyle(next);
    } else {
      settings.setListStyle(next);
    }
  }
}
