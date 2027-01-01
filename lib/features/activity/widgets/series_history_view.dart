import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/activity/controllers/series_history_controller.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_feed_view.dart';
import 'package:mangabaka_app/features/activity/widgets/series_history_list.dart';

class SeriesHistoryView extends StatelessWidget {
  final SeriesHistoryController controller;

  const SeriesHistoryView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => WidgetUtils.responsiveConstraint(
    ActivityFeedView(
      controller: controller.feed,
      emptyKey: 'history_empty',
      header: (_) => SeriesHistoryDates(entry: controller.entry),
      skeleton: const SliverSeriesHistorySkeletons(),
      cards: (cards) => SliverSeriesHistory(cards: cards),
    ),
  );
}
