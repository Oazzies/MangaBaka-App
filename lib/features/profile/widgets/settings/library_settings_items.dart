import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/features/library/models/library_tab_order.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_order_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/general_settings_dialogs.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';

abstract final class LibrarySettingsItems {
  /// [hasSearchPosition] is false on desktop, whose layout has its own place for the field.
  static List<Widget> build(
    BuildContext context, {
    required bool hasSearchPosition,
  }) {
    final l10n = LocalizationService();
    final settings = SettingsManager();
    return [
      SettingsItem(
        icon: Icons.tab,
        title: l10n.translate('library_default'),
        subtitle: GeneralSettingsDialogs.getLibraryTabName(
          settings.addLibraryDefaultTab,
        ),
        onTap: () =>
            GeneralSettingsDialogs.showAddLibraryDefaultTabSelectionDialog(
              context,
            ),
      ),
      const SettingsDivider(),
      SettingsItem(
        icon: Icons.sort_rounded,
        title: l10n.translate('default_library_sort'),
        subtitle: GeneralSettingsDialogs.getLibrarySortName(
          settings.librarySort,
        ),
        onTap: () =>
            GeneralSettingsDialogs.showLibrarySortSelectionDialog(context),
      ),
      const SettingsDivider(),
      SettingsItem(
        icon: Icons.swap_vert_rounded,
        title: l10n.translate('library_tab_order'),
        subtitle: orderSummary(),
        onTap: () => showLibraryTabOrderSheet(context),
      ),
      if (hasSearchPosition) ...[
        const SettingsDivider(),
        SettingsItem(
          icon: Icons.search,
          title: l10n.translate('library_search_position'),
          subtitle: _positionName(settings.librarySearchPosition),
          onTap: () => _pickSearchPosition(context),
        ),
      ],
    ];
  }

  static String orderSummary() => [
    for (final tab in LibraryTabOrder.stored)
      GeneralSettingsDialogs.getLibraryTabName(tab.key),
  ].join(', ');

  static String _positionName(LibrarySearchPosition position) =>
      LocalizationService().translate(switch (position) {
        LibrarySearchPosition.top => 'library_search_top',
        LibrarySearchPosition.icon => 'library_search_icon',
        LibrarySearchPosition.bottom => 'library_search_bottom',
      });

  static void _pickSearchPosition(BuildContext context) =>
      showMbOptionSheet<LibrarySearchPosition>(
        context,
        title: LocalizationService().translate('library_search_position'),
        options: [
          for (final position in LibrarySearchPosition.values)
            (position, _positionName(position)),
        ],
        current: SettingsManager().librarySearchPosition,
        onSelected: SettingsManager().setLibrarySearchPosition,
      );
}
