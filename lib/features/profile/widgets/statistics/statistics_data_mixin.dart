import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';

mixin StatisticsDataMixin<T extends StatefulWidget> on State<T> {
  late final StatisticsService statisticsService;
  bool loading = true;
  String? error;
  LibraryStatistics statistics = StatisticsService.empty;

  LibraryTotals get totals => statistics.totals;

  void initStatistics(StatisticsService service) {
    statisticsService = service;
    fetchStatistics();
  }

  Future<void> fetchStatistics() async {
    try {
      final next = await statisticsService.getStatistics(
        contentPreferences: SettingsManager().contentPreferences,
      );
      if (!mounted) return;
      setState(() {
        statistics = next;
        error = null;
        loading = false;
      });
    } catch (e, st) {
      LoggingService.logger.warning('Statistics failed to load', e, st);
      if (!mounted) return;
      setState(() {
        error = ErrorMessages.describe(e);
        loading = false;
      });
    }
  }
}
