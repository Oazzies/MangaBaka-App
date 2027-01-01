import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_tap.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/widgets/complete_series_dialog.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Where a tap on the home screen widget leads.
abstract final class HomeWidgetNavigation {
  static Future<void> listen() => getIt<HomeWidgetService>().start(
    onOpen: (target) =>
        getIt<DeepLinkService>().whenReady((context) => open(context, target)),
  );

  static Future<void> open(BuildContext context, WidgetTarget target) async {
    final id = target.seriesId;
    final held = id == null
        ? null
        : await getIt<AppDatabase>().libraryEntriesDao.getEntryBySeriesId(id);
    if (!context.mounted) return;
    if (held == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      MainScreen.setTabIndex(NavTabs.library);
      return;
    }

    final entry = DbToApiMapper.libraryEntryFromDb(held);
    final series = entry.series;
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));
    if (!target.isFinished) return;

    final isVolume =
        SettingsManager().libraryProgressType == LibraryProgressType.volumes;
    final total = int.tryParse(
      isVolume ? series.finalVolume : series.totalChapters,
    );
    if (total == null) return;
    // The widget only leads here at the last one, which may still be on its way into the library.
    await maybePromptCompleteSeries(
      context,
      series: series,
      entry: entry,
      libraryService: getIt<LibraryService>(),
      previousChapter: isVolume ? null : total - 1,
      updatedChapter: isVolume ? null : total,
      previousVolume: isVolume ? total - 1 : null,
      updatedVolume: isVolume ? total : null,
    );
  }
}
