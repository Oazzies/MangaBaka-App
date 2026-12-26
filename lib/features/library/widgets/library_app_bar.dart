import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';

/// The search bar stays above the tabs. In phone landscape it takes the title's place, so the
/// entries keep their height.
class LibraryAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isLandscape;
  final Widget search;

  /// Null while signed out: lists live on the account.
  final VoidCallback? onOpenLists;
  final VoidCallback onOpenTransfer;

  final PreferredSizeWidget tabs;

  static const double _maxSearchWidth = 800;
  static const double _searchHeight = 60;

  const LibraryAppBar({
    super.key,
    required this.isLandscape,
    required this.search,
    required this.onOpenLists,
    required this.onOpenTransfer,
    required this.tabs,
  });

  double get _bottomHeight =>
      tabs.preferredSize.height + (isLandscape ? 0 : _searchHeight);

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + _bottomHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final settings = SettingsManager();
    final style = settings.resolvedLibraryListStyle;
    final field = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxSearchWidth),
      child: search,
    );

    return AppBar(
      centerTitle: true,
      automaticallyImplyLeading: false,
      leading: onOpenLists == null
          ? null
          : WidgetUtils.tooltip(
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
      title: isLandscape
          ? field
          : Text(
              l10n.translate('library').toUpperCase(),
              style: AppTypography.display(
                color: context.colors.text,
                fontSize: 20,
              ),
            ),
      actions: [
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
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(_bottomHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isLandscape)
              Container(
                height: _searchHeight,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                alignment: Alignment.center,
                child: field,
              ),
            tabs,
          ],
        ),
      ),
    );
  }

  void _cycleStyle(SettingsManager settings, AppListStyle current) {
    final next = current.next;
    if (settings.separateListStyles) {
      settings.setLibraryListStyle(next);
    } else {
      settings.setListStyle(next);
    }
  }
}
