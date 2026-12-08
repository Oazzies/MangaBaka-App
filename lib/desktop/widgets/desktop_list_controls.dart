import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/list_style_switch.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/sort_options.dart';

enum DesktopListScope { library, browse, stacks }

class DesktopListStyleToggle extends StatefulWidget {
  final DesktopListScope scope;

  const DesktopListStyleToggle({super.key, required this.scope});

  static const Map<AppListStyle, String> _labelKeys = {
    AppListStyle.comfortable: 'list_style_comfortable',
    AppListStyle.compact: 'list_style_compact',
    AppListStyle.minimalList: 'list_style_minimal_list',
    AppListStyle.coverOnlyGrid: 'list_style_cover_only_grid',
    AppListStyle.compactGrid: 'list_style_compact_grid',
  };

  @override
  State<DesktopListStyleToggle> createState() => _DesktopListStyleToggleState();
}

class _DesktopListStyleToggleState extends State<DesktopListStyleToggle> {
  AppListStyle? _pending;

  void _apply(AppListStyle style) {
    final settings = SettingsManager();
    if (!settings.separateListStyles) {
      settings.setListStyle(style);
    } else {
      switch (widget.scope) {
        case DesktopListScope.library:
          settings.setLibraryListStyle(style);
        case DesktopListScope.browse:
          settings.setBrowseListStyle(style);
        case DesktopListScope.stacks:
          settings.setStacksListStyle(style);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) {
        final settings = SettingsManager();
        final l10n = LocalizationService();
        final current = switch (widget.scope) {
          DesktopListScope.library => settings.resolvedLibraryListStyle,
          DesktopListScope.browse => settings.resolvedBrowseListStyle,
          DesktopListScope.stacks => settings.resolvedStacksListStyle,
        };
        if (_pending == current) _pending = null;

        return DesktopSegmented<AppListStyle>(
          value: _pending ?? current,
          segments: [
            for (final style in AppListStyle.values) (style, null, style.icon),
          ],
          tooltipFor: (style) =>
              l10n.translate(DesktopListStyleToggle._labelKeys[style]!),
          onChanged: (style) {
            if (style == (_pending ?? current)) return;
            setState(() => _pending = style);
            ListStyleSwitch.run(() => _apply(style));
          },
        );
      },
    );
  }
}

class DesktopSortMenu extends StatelessWidget {
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onChanged;
  final bool library;

  /// Offers relevance alone and leaves [filters] untouched, so the stored sort returns afterwards.
  final bool relevanceOnly;

  const DesktopSortMenu({
    super.key,
    required this.filters,
    required this.onChanged,
    this.library = false,
    this.relevanceOnly = false,
  });

  /// Sentinel for "no explicit sort" — PopupMenuButton cannot select null.
  static const String _defaultKey = '';

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    if (relevanceOnly) {
      final relevance = l10n.translate('relevance_sort');
      return DesktopMenuButton<String>(
        label: l10n.translate('sort_by'),
        valueLabel: relevance,
        icon: Icons.sort_rounded,
        selected: _defaultKey,
        items: [(_defaultKey, relevance)],
        onSelected: (_) {},
      );
    }
    final options = searchSortOptions(l10n, library: library);
    final current = filters.sortBy ?? _defaultKey;

    return DesktopMenuButton<String>(
      label: l10n.translate('sort_by'),
      valueLabel: options[current] ?? l10n.translate('default'),
      icon: Icons.sort_rounded,
      selected: current,
      items: [
        (_defaultKey, l10n.translate('default')),
        for (final e in options.entries) (e.key, e.value),
      ],
      onSelected: (key) =>
          onChanged(filters.copyWithSortBy(key == _defaultKey ? null : key)),
    );
  }
}
