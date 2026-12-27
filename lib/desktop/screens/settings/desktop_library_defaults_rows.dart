import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_order_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/general_settings_dialogs.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/library_settings_items.dart';

class DesktopLibraryDefaultsRows extends StatelessWidget {
  final LocalizationService l10n;
  final SettingsManager settings;

  const DesktopLibraryDefaultsRows({
    super.key,
    required this.l10n,
    required this.settings,
  });

  static const _tabs = [
    'reading',
    'paused',
    'completed',
    'plan_to_read',
    'dropped',
    'rereading',
    'considering',
  ];

  @override
  Widget build(BuildContext context) {
    final sorts = GeneralSettingsDialogs.librarySortOptions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopSettingRow(
          icon: Icons.tab,
          title: l10n.translate('library_default'),
          control: DesktopMenuButton<String>(
            valueLabel: GeneralSettingsDialogs.getLibraryTabName(
              settings.addLibraryDefaultTab,
            ),
            items: [
              for (final t in _tabs)
                (t, GeneralSettingsDialogs.getLibraryTabName(t)),
            ],
            selected: settings.addLibraryDefaultTab,
            onSelected: settings.setAddLibraryDefaultTab,
          ),
        ),
        const Divider(height: 24),
        DesktopSettingRow(
          icon: Icons.sort_rounded,
          title: l10n.translate('default_library_sort'),
          control: DesktopMenuButton<String>(
            valueLabel: GeneralSettingsDialogs.getLibrarySortName(
              settings.librarySort,
            ),
            items: [for (final e in sorts.entries) (e.key, e.value)],
            selected: settings.librarySort,
            onSelected: settings.setLibrarySort,
          ),
        ),
        const Divider(height: 24),
        DesktopSettingRow(
          icon: Icons.swap_vert_rounded,
          title: l10n.translate('library_tab_order'),
          subtitle: LibrarySettingsItems.orderSummary(),
          control: DesktopIconButton(
            icon: Icons.arrow_forward_rounded,
            tooltip: l10n.translate('library_tab_order'),
            filled: true,
            onPressed: () => showLibraryTabOrderSheet(context),
          ),
        ),
      ],
    );
  }
}
