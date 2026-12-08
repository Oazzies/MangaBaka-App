import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';

/// Builds the controller the profile's recent-activity rail reads; the owner disposes it.
ActivityFeedController recentActivityController(ActivityService service) =>
    ActivityFeedController(
      query: ActivityQuery.forPreferences(),
      pageSize: RecentActivitySection.count,
      load: (query, cursor, limit) =>
          service.mine(query: query, cursor: cursor, limit: limit),
    );

/// The newest cards of the user's own activity, opening the full feed.
class RecentActivitySection extends StatefulWidget {
  static const int count = 16;

  final ActivityService service;
  final double gutter;

  const RecentActivitySection({
    super.key,
    required this.service,
    this.gutter = 0,
  });

  @override
  State<RecentActivitySection> createState() => _RecentActivitySectionState();
}

class _RecentActivitySectionState extends State<RecentActivitySection> {
  late final ActivityFeedController _controller = recentActivityController(
    widget.service,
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
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => ActivityRail(
        title: LocalizationService().translate('activity_recent'),
        cards: _controller.cards,
        loading: _controller.loading,
        error: _controller.error,
        onRetry: _controller.refresh,
        onViewAll: () => ActivityScreen.open(context),
        gutter: widget.gutter,
      ),
    );
  }
}
