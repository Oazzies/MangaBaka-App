import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/activity/desktop_series_history_page.dart';
import 'package:mangabaka_app/features/activity/controllers/series_history_controller.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/activity/widgets/series_history_view.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// What the signed-in user did with one series of their library, newest first.
class SeriesHistoryScreen extends StatefulWidget {
  final String seriesId;
  final String seriesTitle;

  const SeriesHistoryScreen({
    super.key,
    required this.seriesId,
    required this.seriesTitle,
  });

  static Future<void> open(
    BuildContext context, {
    required String seriesId,
    required String seriesTitle,
  }) => Navigator.of(context).push(
    AppTransitions.slideRight(
      SeriesHistoryScreen(seriesId: seriesId, seriesTitle: seriesTitle),
    ),
  );

  @override
  State<SeriesHistoryScreen> createState() => _SeriesHistoryScreenState();
}

class _SeriesHistoryScreenState extends State<SeriesHistoryScreen> {
  late final SeriesHistoryController _controller = SeriesHistoryController(
    service: getIt<ActivityService>(),
    seriesId: int.parse(widget.seriesId),
  );

  @override
  void initState() {
    super.initState();
    _controller.feed.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (DesktopLayout.isActive(context)) {
      return DesktopSeriesHistoryPage(
        controller: _controller,
        seriesTitle: widget.seriesTitle,
      );
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbScreenAppBar(title: LocalizationService().translate('history')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SeriesHistoryView(controller: _controller),
      ),
    );
  }
}
