import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';

export 'package:mangabaka_app/features/profile/screens/recent_activity_owner.dart'
    show RecentActivityOwner;

class DesktopRecentActivity extends StatelessWidget {
  /// Owned by the profile, so cards survive this row scrolling out of the lazy page.
  final ActivityFeedController controller;

  const DesktopRecentActivity({super.key, required this.controller});

  static const double _itemWidth = 130;

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final title = l10n.translate('activity_recent');
    return Padding(
      padding: const EdgeInsets.only(top: DesktopTokens.sectionGap),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final cards = controller.cards;
          if (cards.isNotEmpty || controller.initialLoading) {
            return DesktopCarousel(
              title: title,
              loading: controller.initialLoading,
              itemCount: cards.length,
              itemWidth: DesktopRecentActivity._itemWidth,
              stretch: true,
              itemHeight: (w) => ActivityRailTile.heightFor(context, w),
              onViewAll: () => ActivityScreen.open(context),
              itemBuilder: (context, i) => ActivityRailTile(card: cards[i]),
            );
          }
          final error = controller.error;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopSectionTitle(title: title),
              SizedBox(
                height:
                    ActivityRailTile.heightFor(
                      context,
                      DesktopRecentActivity._itemWidth,
                    ) +
                    DesktopCarousel.liftRoom,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        error != null
                            ? ErrorMessages.describe(error, l10n)
                            : l10n.translate('activity_empty'),
                        style: AppTypography.sans(
                          color: context.colors.textMuted,
                          fontSize: 14,
                        ),
                      ),
                      if (error != null)
                        TextButton(
                          onPressed: controller.refresh,
                          child: Text(l10n.translate('retry')),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
