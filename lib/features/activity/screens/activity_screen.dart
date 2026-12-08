import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/activity/desktop_activity_page.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_feed_view.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Every activity card of [username], or of the signed-in user when null, paged by scrolling.
class ActivityScreen extends StatefulWidget {
  final String? username;

  const ActivityScreen({super.key, this.username});

  static Future<void> open(BuildContext context, {String? username}) =>
      Navigator.of(
        context,
      ).push(AppTransitions.slideRight(ActivityScreen(username: username)));

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final ActivityService _service = getIt<ActivityService>();
  late final ActivityFeedController _controller = ActivityFeedController(
    query: ActivityQuery.forPreferences(),
    load: (query, cursor, limit) => switch (widget.username) {
      final name? => _service.forUser(
        name,
        query: query,
        cursor: cursor,
        limit: limit,
      ),
      null => _service.mine(query: query, cursor: cursor, limit: limit),
    },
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
    if (DesktopLayout.isActive(context)) {
      return DesktopActivityPage(controller: _controller);
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbScreenAppBar(
        title: LocalizationService().translate('activity'),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ActivityFeedView(controller: _controller),
      ),
    );
  }
}
