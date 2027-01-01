import 'dart:math';

import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_snapshot.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_covers.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_library.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/widgets/progress_overflow_dialog.dart';

/// Puts together what the widget shows now.
class WidgetSnapshots {
  WidgetSnapshots({
    required WidgetLibrary library,
    required WidgetCovers covers,
    required ProfileAuthService auth,
  }) : _library = library,
       _covers = covers,
       _auth = auth;

  final WidgetLibrary _library;
  final WidgetCovers _covers;
  final ProfileAuthService _auth;

  static const int maxRows = 20;

  Future<WidgetSnapshot> read() async {
    if (!_auth.isLoggedIn) {
      return _snapshot(WidgetView.signedOut, buttonKey: 'sign_in');
    }
    final settings = SettingsManager();
    final entries = LibraryFilterHelper(
      allEntries: await _library.load(),
      query: '',
      contentPreferences: settings.contentPreferences,
      defaultSortBy: 'updated_at',
    ).getFilteredAndSorted();
    final account = await _auth.libraryOwnerId();
    if (entries.isEmpty) {
      return _snapshot(
        WidgetView.empty,
        account: account,
        messageKey: 'widget_empty',
        buttonKey: 'widget_open_library',
      );
    }
    return _snapshot(
      WidgetView.rows,
      account: account,
      rows: [for (final entry in entries.take(maxRows)) await _row(entry)],
    );
  }

  WidgetSnapshot _snapshot(
    WidgetView view, {
    String? account,
    List<WidgetRow> rows = const [],
    String? messageKey,
    String? buttonKey,
  }) {
    final l10n = LocalizationService();
    final themes = ThemeController();
    final followsSystem = themes.mode == AppThemeMode.system;
    final isVolume = _isVolume;
    String text(String? key) => key == null ? '' : l10n.translate(key);
    return WidgetSnapshot(
      view: view,
      light: followsSystem ? themes.lightPalette : themes.current,
      dark: followsSystem ? themes.darkPalette : themes.current,
      account: account,
      rows: rows,
      message: text(messageKey),
      button: text(buttonKey),
      addLabel: text(isVolume ? 'widget_add_volume' : 'widget_add_chapter'),
      undoLabel: text('widget_undo'),
      finishLabel: text('widget_finish'),
    );
  }

  static bool get _isVolume =>
      SettingsManager().libraryProgressType == LibraryProgressType.volumes;

  Future<WidgetRow> _row(LibraryEntry entry) async {
    final series = entry.series;
    final isVolume = _isVolume;
    final value =
        (isVolume ? entry.progressVolume : entry.progressChapter) ?? 0;
    final read = int.tryParse(
      isVolume ? series.finalVolume : series.totalChapters,
    );
    final total = read != null && read > 0 ? read : null;
    final (last, asksAtLast) = endOf(
      value: value,
      total: total,
      seriesStatus: series.status,
    );
    final unit = isVolume ? 'volume' : 'chapter';
    return WidgetRow(
      seriesId: series.id,
      title: series.displayTitle,
      coverUrl: series.coverUrl,
      coverPath: await _covers.pathOf(series.coverUrl),
      isBlurred: SettingsManager().blurredContentRatings.contains(
        series.contentRating.toLowerCase(),
      ),
      isVolume: isVolume,
      value: value,
      last: last,
      asksAtLast: asksAtLast,
      progress: LocalizationService()
          .translate(total == null ? 'widget_$unit' : 'widget_${unit}_of_total')
          .replaceAll('{total}', '$total'),
    );
  }

  /// The app may ask two things: whether a finished series is completed, and whether to go over
  /// its total. The widget can't ask, so a +1 stops there.
  static (int? last, bool asksAtLast) endOf({
    required int value,
    required int? total,
    required String seriesStatus,
  }) {
    if (total == null) return (null, false);
    final settings = SettingsManager();
    if (settings.autoCompleteSeriesStatus == AutoCompleteProgressMode.prompt &&
        seriesStatus.toLowerCase() == 'completed' &&
        value <= total) {
      return (total, true);
    }
    final end = max(value, total);
    final isOpen =
        evaluateProgressOverflow(
          mode: settings.progressOverflow,
          newValue: end + 1,
          total: total,
          seriesStatus: seriesStatus,
        ) ==
        ProgressOverflowDecision.allowed;
    return (isOpen ? null : end, false);
  }
}
