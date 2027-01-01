import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_row.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

typedef OpenReleaseWork =
    void Function(BuildContext context, UpcomingData data, SeriesWork work);

/// What a notification for several volumes stands for.
class ReleaseDaySheet extends StatelessWidget {
  final ReleaseReminder reminder;
  final OpenReleaseWork onOpenSeries;
  final OpenReleaseWork onOpenWork;

  const ReleaseDaySheet({
    super.key,
    required this.reminder,
    required this.onOpenSeries,
    required this.onOpenWork,
  });

  static Future<void> show(
    BuildContext context, {
    required ReleaseReminder reminder,
    required OpenReleaseWork onOpenSeries,
    required OpenReleaseWork onOpenWork,
  }) => showAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.background,
    builder: (_) => ReleaseDaySheet(
      reminder: reminder,
      onOpenSeries: onOpenSeries,
      onOpenWork: onOpenWork,
    ),
  );

  static const double _pad = AppConstants.horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final data = reminder.toUpcoming();
    final day = reminder.day;
    final releases = <UpcomingRelease>[
      for (final v in reminder.volumes) v.release,
    ];
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdaptiveSheetHandle(width: 40, topSpacing: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(_pad, 20, _pad, 12),
            child: Text(
              '${UpcomingDayLabel.relative(day)} · ${UpcomingDayLabel.date(day)}'
                  .toUpperCase(),
              style: AppTypography.display(
                color: context.colors.text,
                fontSize: 20,
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(_pad, 0, _pad, 16),
              child: Column(
                spacing: 8,
                children: [
                  for (final release in releases)
                    SizedBox(
                      height: UpcomingReleaseRow.heightOf(context),
                      child: UpcomingReleaseRow(
                        data: data,
                        release: release,
                        onOpenSeries: () =>
                            onOpenSeries(context, data, release.work),
                        onOpenWork: (work) => onOpenWork(context, data, work),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
