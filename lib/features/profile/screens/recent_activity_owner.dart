import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/recent_activity_section.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';

/// Holds the recent-activity rail's cards for the screen's life and reloads them with the profile.
mixin RecentActivityOwner<T extends StatefulWidget> on ProfileDataMixin<T> {
  ActivityFeedController? _recentActivity;

  ActivityFeedController get recentActivity =>
      _recentActivity ??= recentActivityController(getIt<ActivityService>());

  @override
  void loadProfileData() {
    super.loadProfileData();
    recentActivity.refresh();
  }

  @override
  Future<void> bootstrap() {
    recentActivity.refresh();
    return super.bootstrap();
  }

  @override
  void clearProfileData() {
    super.clearProfileData();
    _recentActivity?.clear();
  }

  @override
  void dispose() {
    _recentActivity?.dispose();
    super.dispose();
  }
}
