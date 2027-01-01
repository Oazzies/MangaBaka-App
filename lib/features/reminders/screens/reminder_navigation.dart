import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/reminders/widgets/release_day_sheet.dart';

/// Where a tapped release reminder leads.
abstract final class ReminderNavigation {
  static void listen() => getIt<ReleaseReminderService>().init(
    onOpen: (day) =>
        getIt<DeepLinkService>().whenReady((context) => openDay(context, day)),
  );

  /// The series of a single volume, the list of several. Without either, as when a date moved
  /// after the notification went out, the user's own releases in the calendar.
  static Future<void> openDay(BuildContext context, DateTime day) async {
    ReleaseReminder? reminder;
    try {
      reminder = await getIt<ReleaseReminderService>().reminderOn(day);
    } catch (e, st) {
      LoggingService.logger.warning('Tapped reminder not found', e, st);
    }
    if (!context.mounted) return;
    switch (reminder?.volumes) {
      case null:
        UpcomingWorksScreen.open(context, onlyLibrary: true);
      case [final only]:
        openUpcomingSeries(context, reminder!.toUpcoming(), only.release.work);
      case _:
        await ReleaseDaySheet.show(
          context,
          reminder: reminder!,
          onOpenSeries: openUpcomingSeries,
          onOpenWork: (context, _, work) =>
              WorkDetailScreen.open(context, id: work.id, initial: work),
        );
    }
  }
}
