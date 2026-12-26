import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_list_dialog.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/content_rating_filter.dart';

class SearchFilterTypeStatusSection extends StatelessWidget {
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onFiltersChanged;
  final LocalizationService l10n;
  final List<String> types;
  final List<String> statuses;
  final bool showPublisher;

  const SearchFilterTypeStatusSection({
    super.key,
    required this.filters,
    required this.onFiltersChanged,
    required this.l10n,
    required this.types,
    required this.statuses,
    this.showPublisher = true,
  });

  void _showFilterSheet(
    BuildContext context, {
    required String title,
    required List<Map<String, dynamic>> items,
    required List<String> includes,
    required List<String> excludes,
    required Function(List<String>, List<String>) onApply,
  }) {
    showAdaptiveSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FilterListDialog(
        title: title,
        items: items,
        idKey: 'value',
        nameKey: 'label',
        initialIncludes: includes,
        initialExcludes: excludes,
        onApply: onApply,
      ),
    );
  }

  Future<void> _askPublisher(BuildContext context) async {
    final text = TextEditingController(text: filters.publisher.join(', '));
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: Text(l10n.translate('filter_publisher')),
        content: TextField(
          controller: text,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.translate('filter_publisher_hint'),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(text.text),
            child: Text(l10n.translate('apply')),
          ),
        ],
      ),
    );
    text.dispose();
    if (result == null) return;
    onFiltersChanged(
      filters.copyWith(
        publisher: [
          for (final p in result.split(','))
            if (p.trim().isNotEmpty) p.trim(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsGroup(
          children: [
            SettingsItem(
              icon: Icons.auto_awesome_outlined,
              title: l10n.translate('type'),
              subtitle: filters.type.isEmpty && filters.typeNot.isEmpty
                  ? l10n.translate('any')
                  : '${filters.type.length} ${l10n.translate('included')}, ${filters.typeNot.length} ${l10n.translate('excluded')}',
              isFirst: true,
              onTap: () => _showFilterSheet(
                context,
                title: l10n.translate('type'),
                items: types
                    .map(
                      (t) => {'value': t, 'label': l10n.translate('type_$t')},
                    )
                    .toList(),
                includes: filters.type,
                excludes: filters.typeNot,
                onApply: (inc, exc) =>
                    onFiltersChanged(filters.copyWith(type: inc, typeNot: exc)),
              ),
            ),
            const SettingsDivider(),
            SettingsItem(
              icon: Icons.history_outlined,
              title: l10n.translate('status'),
              subtitle: filters.status.isEmpty && filters.statusNot.isEmpty
                  ? l10n.translate('any')
                  : '${filters.status.length} ${l10n.translate('included')}, ${filters.statusNot.length} ${l10n.translate('excluded')}',
              onTap: () => _showFilterSheet(
                context,
                title: l10n.translate('status'),
                items: statuses
                    .map(
                      (s) => {'value': s, 'label': l10n.translate('status_$s')},
                    )
                    .toList(),
                includes: filters.status,
                excludes: filters.statusNot,
                onApply: (inc, exc) => onFiltersChanged(
                  filters.copyWith(status: inc, statusNot: exc),
                ),
              ),
            ),
            const SettingsDivider(),
            SettingsItem(
              icon: Icons.shield_outlined,
              isLast: !showPublisher,
              title: l10n.translate('content_rating'),
              subtitle:
                  filters.contentRating.isEmpty &&
                      filters.contentRatingNot.isEmpty
                  ? l10n.translate('any')
                  : '${filters.contentRating.length} ${l10n.translate('included')}, ${filters.contentRatingNot.length} ${l10n.translate('excluded')}',
              onTap: () => _showFilterSheet(
                context,
                title: l10n.translate('content_rating'),
                items: ContentRatingFilter.all
                    .map((r) => {'value': r, 'label': l10n.translate(r)})
                    .toList(),
                includes: filters.contentRating,
                excludes: filters.contentRatingNot,
                onApply: (inc, exc) => onFiltersChanged(
                  filters.copyWith(contentRating: inc, contentRatingNot: exc),
                ),
              ),
            ),
            if (showPublisher) ...[
              const SettingsDivider(),
              SettingsItem(
                icon: Icons.business_outlined,
                title: l10n.translate('filter_publisher'),
                subtitle: filters.publisher.isEmpty
                    ? l10n.translate('any')
                    : filters.publisher.join(', '),
                isLast: true,
                onTap: () => _askPublisher(context),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
