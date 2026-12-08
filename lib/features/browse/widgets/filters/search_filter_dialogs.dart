import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/sort_selection_dialog.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/licensed_status_dialog.dart';

class SearchFilterDialogs {
  static void showSortSelectionDialog({
    required BuildContext context,
    required LocalizationService l10n,
    required Map<String, String> sortOptions,
    required SearchFilters currentFilters,
    required ValueChanged<String?> onSortSelected,
    String? defaultLabel,
  }) {
    SortSelectionDialog.show(
      context: context,
      l10n: l10n,
      sortOptions: sortOptions,
      defaultLabel: defaultLabel,
      currentFilters: currentFilters,
      onSortSelected: onSortSelected,
    );
  }

  static void showHasAnimeDialog({
    required BuildContext context,
    required LocalizationService l10n,
    required SearchFilters currentFilters,
    required ValueChanged<bool?> onStatusSelected,
  }) {
    LicensedStatusDialog.show(
      context: context,
      l10n: l10n,
      currentFilters: currentFilters,
      onStatusSelected: onStatusSelected,
      titleKey: 'has_anime',
      selected: (f) => f.hasAnime,
    );
  }

  static void showLicensedStatusDialog({
    required BuildContext context,
    required LocalizationService l10n,
    required SearchFilters currentFilters,
    required ValueChanged<bool?> onStatusSelected,
  }) {
    LicensedStatusDialog.show(
      context: context,
      l10n: l10n,
      currentFilters: currentFilters,
      onStatusSelected: onStatusSelected,
    );
  }
}
