import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/utils/number_utils.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class LibraryTabBar extends StatelessWidget implements PreferredSizeWidget {
  final TabController controller;
  final List<LibraryTabDefinition> tabs;

  final Map<String, int> counts;

  final bool isLandscape;

  /// A tab and the two pixels a [TabBar] keeps for its indicator.
  static const double height = 50;

  const LibraryTabBar({
    super.key,
    required this.controller,
    required this.tabs,
    required this.counts,
    required this.isLandscape,
  });

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final showCounts = SettingsManager().showLibraryTabCounts;

    return AnimatedBuilder(
      // Animates the colour blend mid-swipe; the controller alone notifies only once it settles.
      animation: controller.animation ?? controller,
      builder: (context, _) {
        final position =
            controller.animation?.value ?? controller.index.toDouble();
        final maxIndex = tabs.length - 1;
        final lower = position.floor().clamp(0, maxIndex);
        final upper = position.ceil().clamp(0, maxIndex);
        final t = (position - lower).clamp(0.0, 1.0);

        final indicatorColor =
            Color.lerp(
              context.colors.forState(tabs[lower].key),
              context.colors.forState(tabs[upper].key),
              t,
            ) ??
            context.colors.forState(tabs[lower].key);

        return TabBar(
          controller: controller,
          isScrollable: true,
          tabAlignment: isLandscape ? TabAlignment.center : TabAlignment.start,
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: indicatorColor,
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          indicatorPadding: const EdgeInsets.symmetric(
            horizontal: 5,
            vertical: 6,
          ),
          labelPadding: EdgeInsets.zero,
          overlayColor: WidgetStateProperty.all(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          tabs: [
            for (var i = 0; i < tabs.length; i++)
              _LibraryTab(
                label: l10n.translate(tabs[i].key),
                stateKey: tabs[i].key,
                count: showCounts ? (counts[tabs[i].key] ?? 0) : null,
                selectionWeight: (1.0 - (position - i).abs()).clamp(0.0, 1.0),
              ),
          ],
        );
      },
    );
  }
}

class _LibraryTab extends StatelessWidget implements PreferredSizeWidget {
  final String label;
  final String stateKey;

  final int? count;

  final double selectionWeight;

  const _LibraryTab({
    required this.label,
    required this.stateKey,
    required this.count,
    required this.selectionWeight,
  });

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final onColor = context.colors.onForState(stateKey);
    final labelColor =
        Color.lerp(context.colors.text, onColor, selectionWeight) ??
        context.colors.text;

    return Tab(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: AppTypography.display(fontSize: 13, color: labelColor),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Text(
                NumberUtils.formatCount(count!),
                style: AppTypography.display(
                  fontSize: 12,
                  color:
                      Color.lerp(
                        context.colors.textMuted,
                        onColor.withValues(alpha: 0.6),
                        selectionWeight,
                      ) ??
                      context.colors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
