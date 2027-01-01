import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/reminders/widgets/release_reminder_switch.dart';

/// With the divider above it, as neither is there on a system without planned notifications.
class DesktopReminderRow extends StatelessWidget {
  final ReleaseReminderService service;

  const DesktopReminderRow({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        if (!service.available) return const SizedBox.shrink();
        final l10n = LocalizationService();
        return Column(
          children: [
            const Divider(height: 24),
            DesktopSettingRow(
              icon: Icons.notifications_outlined,
              title: l10n.translate('release_reminders'),
              subtitle: l10n.translate('release_reminders_subtext'),
              control: Switch(
                value: service.enabled,
                onChanged: (v) => switchReleaseReminders(context, service, v),
              ),
            ),
          ],
        );
      },
    );
  }
}
