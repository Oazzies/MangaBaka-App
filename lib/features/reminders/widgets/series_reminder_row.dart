import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';

/// One series' own switch, in the series page's library card. Only there while reminders are on.
class SeriesReminderRow extends StatelessWidget {
  final ReleaseReminderService service;
  final String seriesId;
  final String state;

  const SeriesReminderRow({
    super.key,
    required this.service,
    required this.seriesId,
    required this.state,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      if (!service.enabled) return const SizedBox.shrink();
      final c = context.colors;
      final on = service.isOnFor(seriesId, state);
      void set(bool value) => service.setFor(seriesId, state, value);
      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.border, width: 1)),
        ),
        child: MergeSemantics(
          child: InkWell(
            key: const ValueKey('series_reminder_row'),
            onTap: () => set(!on),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    LocalizationService()
                        .translate('release_reminders')
                        .toUpperCase(),
                    style: AppTypography.displayLabel(
                      color: c.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                Switch(
                  value: on,
                  onChanged: set,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
