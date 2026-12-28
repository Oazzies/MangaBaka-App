import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/design/lucide_icon.dart';
import 'package:mangabaka_app/core/widgets/design/mb_icons.dart';
import 'package:mangabaka_app/features/browse/models/browse_chart.dart';
import 'package:mangabaka_app/features/browse/screens/browse_publishers_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/browse_format_picker.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/shortcut_button.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/shortcut_section.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/shared/transitions/expand_route.dart';

class BrowseShortcuts extends StatelessWidget {
  static const double _twoColumns = 450;
  static const double _threeColumns = 750;

  const BrowseShortcuts({super.key});

  static void _open(BuildContext context, ExpandSource from, Widget page) {
    // Otherwise the keyboard comes back up on return.
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(AppTransitions.expandFrom(from, page));
  }

  static Widget _chart(BrowseChart chart, BrowseFormat format) {
    final l10n = LocalizationService();
    return BrowseResultsScreen(
      sortType: l10n.translate(chart.labelKey),
      sortBy: chart.sortBy,
      type: format.type,
      subtitle: format.type == null ? null : l10n.translate(format.labelKey),
    );
  }

  static Widget _iconFor(BrowseChart chart) => switch (chart) {
    BrowseChart.trending => const Icon(Icons.trending_up_rounded),
    BrowseChart.popular => const MbLucideIcon(LucideGlyph.star),
    BrowseChart.topRated => const MbLucideIcon(LucideGlyph.heart),
    BrowseChart.recentlyAdded => const Icon(Icons.schedule_rounded),
    BrowseChart.random => const MbLucideIcon(LucideGlyph.dices),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
    builder: (context, _) {
      final l10n = LocalizationService();
      final format = SettingsManager().browseFormat;
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            ShortcutSection(
              header: l10n.translate('general'),
              buttonHeight: ShortcutButton.stackedHeight,
              columnsFor: (width) => width < _twoColumns ? 2 : 4,
              buttons: [
                _feature(
                  l10n.translate('mix'),
                  const MbLucideIcon(LucideGlyph.flaskConical),
                  (from) => _open(context, from, const MixScreen()),
                ),
                _feature(
                  l10n.translate('discovery_queue'),
                  // The same compass as the Browse tab.
                  const Icon(MbIcons.compass),
                  (from) => _open(context, from, const DiscoveryQueueScreen()),
                ),
                _feature(
                  l10n.translate('stacks'),
                  const Icon(Icons.layers_rounded),
                  (from) => _open(context, from, const StacksHubScreen()),
                ),
                _feature(
                  l10n.translate('publishers'),
                  const Icon(Icons.business_rounded),
                  (from) =>
                      _open(context, from, const BrowsePublishersScreen()),
                ),
              ],
            ),
            ShortcutSection(
              header: l10n.translate('discover'),
              buttonHeight: ShortcutButton.rowHeight,
              columnsFor: (width) => width < _twoColumns
                  ? 1
                  : width < _threeColumns
                  ? 2
                  : 3,
              picker: BrowseFormatPicker(
                selected: format,
                onSelected: SettingsManager().setBrowseFormat,
              ),
              buttons: [
                for (final chart in BrowseChart.values)
                  ShortcutButton(
                    label: l10n.translate(chart.labelKey),
                    icon: _iconFor(chart),
                    onPressed: (from) =>
                        _open(context, from, _chart(chart, format)),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );

  static Widget _feature(
    String label,
    Widget icon,
    ValueChanged<ExpandSource> onPressed,
  ) => ShortcutButton(
    label: label,
    icon: icon,
    onPressed: onPressed,
    stacked: true,
  );
}
