import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';

class SearchPositionItem extends StatelessWidget {
  final String titleKey;

  /// What stands under a field at the top differs per screen.
  final String topKey;
  final SearchBarPosition position;
  final ValueChanged<SearchBarPosition> onSelected;

  const SearchPositionItem({
    super.key,
    required this.titleKey,
    required this.topKey,
    required this.position,
    required this.onSelected,
  });

  String _name(SearchBarPosition position) =>
      LocalizationService().translate(switch (position) {
        SearchBarPosition.top => topKey,
        SearchBarPosition.icon => 'library_search_icon',
        SearchBarPosition.bottom => 'library_search_bottom',
      });

  @override
  Widget build(BuildContext context) {
    final title = LocalizationService().translate(titleKey);
    return SettingsItem(
      icon: Icons.search,
      title: title,
      subtitle: _name(position),
      onTap: () => showMbOptionSheet<SearchBarPosition>(
        context,
        title: title,
        options: [
          for (final position in SearchBarPosition.values)
            (position, _name(position)),
        ],
        current: position,
        onSelected: onSelected,
      ),
    );
  }
}
