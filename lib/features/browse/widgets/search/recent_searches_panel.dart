import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/browse/services/recent_searches.dart';

class RecentSearchesPanel extends StatelessWidget {
  final ValueChanged<String> onPicked;

  const RecentSearchesPanel({super.key, required this.onPicked});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([SettingsManager(), LocalizationService()]),
    builder: (context, _) {
      final searches = SettingsManager().recentSearches;
      // responsive-ok: at most a few rows of a fixed height, on phones and tablets only
      return AnimatedSize(
        duration: AppMotion.fast,
        curve: AppMotion.enter,
        alignment: Alignment.topCenter,
        child: searches.isEmpty
            ? const SizedBox(width: double.infinity)
            : Container(
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: BorderRadius.circular(AppConstants.largeRadius),
                  boxShadow: context.colors.softShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final search in searches)
                        _RecentSearch(
                          key: ValueKey(search),
                          search: search,
                          onPicked: () => onPicked(search),
                        ),
                      if (searches.length > 1) const _ClearAll(),
                    ],
                  ),
                ),
              ),
      );
    },
  );
}

class _RecentSearch extends StatelessWidget {
  final String search;
  final VoidCallback onPicked;

  const _RecentSearch({
    super.key,
    required this.search,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onPicked,
    child: Row(
      children: [
        const SizedBox(width: 16),
        Icon(Icons.history_rounded, size: 20, color: context.colors.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            search,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(color: context.colors.text, fontSize: 15),
          ),
        ),
        IconButton(
          tooltip: LocalizationService()
              .translate('recent_search_remove')
              .replaceAll('{query}', search),
          icon: Icon(
            Icons.close_rounded,
            size: 18,
            color: context.colors.textMuted,
          ),
          onPressed: () => RecentSearches.remove(search),
        ),
      ],
    ),
  );
}

class _ClearAll extends StatelessWidget {
  const _ClearAll();

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: RecentSearches.clear,
    child: Container(
      height: 48,
      alignment: Alignment.center,
      child: Text(
        LocalizationService().translate('clear_all'),
        style: AppTypography.sans(
          color: context.colors.accent,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}
