import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/series_languages.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_list_dialog.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';

class SearchFilterLanguageSection extends StatelessWidget {
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onFiltersChanged;
  final LocalizationService l10n;

  const SearchFilterLanguageSection({
    super.key,
    required this.filters,
    required this.onFiltersChanged,
    required this.l10n,
  });

  /// Says so when one more language is more than the API takes.
  static bool accepts(
    BuildContext context,
    List<String> include,
    List<String> exclude,
  ) {
    if (SeriesLanguages.fits(include) && SeriesLanguages.fits(exclude)) {
      return true;
    }
    AppSnackBar.show(
      context,
      LocalizationService().translate('too_many_languages'),
    );
    return false;
  }

  void _pick(
    BuildContext context, {
    required String title,
    required List<String> includes,
    required List<String> excludes,
    required Function(List<String>, List<String>) onApply,
  }) {
    showAdaptiveForm<void>(
      context: context,
      title: title,
      scrollable: false,
      builder: (context) => FilterListDialog(
        title: title,
        searchHint: l10n.translate('search_languages'),
        items: SeriesLanguages.options(l10n),
        idKey: 'value',
        nameKey: 'label',
        initialIncludes: includes,
        initialExcludes: excludes,
        accepts: (inc, exc) => accepts(context, inc, exc),
        onApply: onApply,
      ),
    );
  }

  String _summary(List<String> includes, List<String> excludes) =>
      includes.isEmpty && excludes.isEmpty
      ? l10n.translate('any')
      : '${includes.length} ${l10n.translate('included')}, '
            '${excludes.length} ${l10n.translate('excluded')}';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(title: l10n.translate('language')),
        SettingsGroup(
          children: [
            SettingsItem(
              icon: Icons.translate,
              title: l10n.translate('available_in'),
              subtitle: _summary(
                filters.availableLanguage,
                filters.availableLanguageNot,
              ),
              isFirst: true,
              onTap: () => _pick(
                context,
                title: l10n.translate('available_in'),
                includes: filters.availableLanguage,
                excludes: filters.availableLanguageNot,
                onApply: (inc, exc) => onFiltersChanged(
                  filters.copyWith(
                    availableLanguage: inc,
                    availableLanguageNot: exc,
                  ),
                ),
              ),
            ),
            const SettingsDivider(),
            SettingsItem(
              icon: Icons.language,
              title: l10n.translate('originally_published_in'),
              subtitle: _summary(
                filters.originalLanguage,
                filters.originalLanguageNot,
              ),
              isLast: true,
              onTap: () => _pick(
                context,
                title: l10n.translate('originally_published_in'),
                includes: filters.originalLanguage,
                excludes: filters.originalLanguageNot,
                onApply: (inc, exc) => onFiltersChanged(
                  filters.copyWith(
                    originalLanguage: inc,
                    originalLanguageNot: exc,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
