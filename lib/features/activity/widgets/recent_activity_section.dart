import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';

/// Builds the controller the profile's recent-activity rail reads; the owner disposes it.
ActivityFeedController recentActivityController(ActivityService service) =>
    ActivityFeedController.own(service, pageSize: RecentActivitySection.count);

/// The newest cards of the user's own activity, opening the full feed. Reads [controller] when
/// given, which its owner loads; otherwise loads its own from [service].
class RecentActivitySection extends StatefulWidget {
  static const int count = 16;

  final ActivityService? service;
  final ActivityFeedController? controller;
  final double gutter;

  const RecentActivitySection({
    super.key,
    this.service,
    this.controller,
    this.gutter = 0,
  }) : assert(service != null || controller != null);

  @override
  State<RecentActivitySection> createState() => _RecentActivitySectionState();
}

class _RecentActivitySectionState extends State<RecentActivitySection> {
  ActivityFeedController? _owned;

  ActivityFeedController get _controller => widget.controller ?? _owned!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _owned = recentActivityController(widget.service!)..refresh();
    }
  }

  @override
  void dispose() {
    _owned?.dispose();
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
        onViewAll: () => ActivityScreen.open(context).then((_) {
          if (mounted) _controller.refresh();
        }),
        gutter: widget.gutter,
      ),
    );
  }
}
