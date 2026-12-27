import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_tab_order.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_order_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/general_settings_dialogs.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';

/// The Library's own rows on the Content page.
abstract final class LibrarySettingsItems {
  static List<Widget> build(BuildContext context) {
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
    ];
  }

  static String orderSummary() => [
    for (final tab in LibraryTabOrder.stored)
      GeneralSettingsDialogs.getLibraryTabName(tab.key),
  ].join(', ');
}
