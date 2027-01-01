import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/controllers/series_history_controller.dart';
import 'package:mangabaka_app/features/activity/widgets/series_history_view.dart';

class DesktopSeriesHistoryPage extends StatelessWidget {
  final SeriesHistoryController controller;
  final String seriesTitle;

  const DesktopSeriesHistoryPage({
    super.key,
    required this.controller,
    required this.seriesTitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopPageHeader(
            leading: DesktopIconButton(
              icon: Icons.arrow_back_rounded,
              onPressed: Navigator.of(context).maybePop,
            ),
            title: LocalizationService().translate('history'),
            subtitle: seriesTitle,
          ),
          Expanded(child: SeriesHistoryView(controller: controller)),
        ],
      ),
    );
  }
}
