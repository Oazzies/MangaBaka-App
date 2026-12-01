import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_choice_sheet.dart';

class LicensedStatusDialog {
  static void show({
    required BuildContext context,
    required LocalizationService l10n,
    required SearchFilters currentFilters,
    required ValueChanged<bool?> onStatusSelected,
    String titleKey = 'licensed_status',
    bool? Function(SearchFilters filters)? selected,
  }) {
    FilterChoiceSheet.show<bool?>(
      context: context,
      title: l10n.translate(titleKey),
      options: [
        (null, l10n.translate('any')),
        (true, l10n.translate('yes')),
        (false, l10n.translate('no')),
      ],
      selected: (selected ?? (f) => f.isLicensed)(currentFilters),
      onSelected: onStatusSelected,
    );
  }
}
