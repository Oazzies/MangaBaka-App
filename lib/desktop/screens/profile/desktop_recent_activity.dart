import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/activity/widgets/recent_activity_section.dart';

/// The desktop profile's recent-activity row; the phone profile shows [RecentActivitySection].
class DesktopRecentActivity extends StatefulWidget {
  final ActivityService? service;

  const DesktopRecentActivity({super.key, this.service});

  static const double _itemWidth = 130;

  @override
  State<DesktopRecentActivity> createState() => _DesktopRecentActivityState();
}

class _DesktopRecentActivityState extends State<DesktopRecentActivity> {
  late final ActivityFeedController _controller = recentActivityController(
    widget.service ?? getIt<ActivityService>(),
  );

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final title = l10n.translate('activity_recent');
    return Padding(
      padding: const EdgeInsets.only(top: DesktopTokens.sectionGap),
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final cards = _controller.cards;
          if (cards.isNotEmpty || _controller.initialLoading) {
            return DesktopCarousel(
              title: title,
              loading: _controller.initialLoading,
              itemCount: cards.length,
              itemWidth: DesktopRecentActivity._itemWidth,
              stretch: true,
              itemHeight: (w) => ActivityRailTile.heightFor(context, w),
              onViewAll: () => ActivityScreen.open(context),
              itemBuilder: (context, i) => ActivityRailTile(card: cards[i]),
            );
          }
          final error = _controller.error;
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
                          onPressed: _controller.refresh,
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
