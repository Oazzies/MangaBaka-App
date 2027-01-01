import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/settings_components.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';

/// Says so when the system keeps notifications off, as only its own settings can change that.
Future<void> switchReleaseReminders(
  BuildContext context,
  ReleaseReminderService service,
  bool value,
) async {
  final allowed = await service.setEnabled(value);
  if (allowed || !context.mounted) return;
  final l10n = LocalizationService();
  AppSnackBar.show(
    context,
    l10n.translate('release_reminders_denied'),
    isError: true,
    duration: const Duration(seconds: 6),
    action: SnackBarAction(
      label: l10n.translate('settings'),
      onPressed: service.openSystemSettings,
    ),
  );
}

/// With the divider above it, as neither is there on a system without planned notifications.
class ReleaseReminderSettingsItem extends StatelessWidget {
  final ReleaseReminderService service;

  const ReleaseReminderSettingsItem({super.key, required this.service});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      if (!service.available) return const SizedBox.shrink();
      final l10n = LocalizationService();
      return Column(
        children: [
          const SettingsDivider(),
          SettingsSwitchItem(
            icon: Icons.notifications_outlined,
            title: l10n.translate('release_reminders'),
            subtitle: l10n.translate('release_reminders_subtext'),
            value: service.enabled,
            onChanged: (v) => switchReleaseReminders(context, service, v),
          ),
        ],
      );
    },
  );
}
