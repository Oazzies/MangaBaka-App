import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// Which sections Home shows and in what order. Every change is stored as it is made.
class HomeCustomizeScreen extends StatelessWidget {
  const HomeCustomizeScreen({super.key});

  static const double _maxWidth = 640;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
    builder: (context, _) {
      final l10n = LocalizationService();
      final layout = HomeLayout.stored();
      final signedIn = getIt<ProfileAuthService>().isLoggedIn;
      final listed = [
        for (final s in layout.order)
          if (signedIn || !s.needsAccount) s,
      ];
      return Scaffold(
        backgroundColor: context.colors.background,
        appBar: mbScreenAppBar(
          title: l10n.translate('home_customize'),
          actions: [
            TextButton(
              onPressed: layout.isInitial ? null : HomeLayout.initial.store,
              child: Text(l10n.translate('reset')),
            ),
            SizedBox(
              width: DesktopLayout.isActive(context)
                  ? DesktopTokens.windowControlsClearance
                  : 4,
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: WidgetUtils.responsiveConstraint(
            ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: EdgeInsets.fromLTRB(
                AppConstants.horizontalPadding,
                8,
                AppConstants.horizontalPadding,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: listed.length,
              onReorderItem: (from, to) =>
                  layout.moved(listed, from, to).store(),
              itemBuilder: (context, i) => _SectionRow(
                key: ValueKey(listed[i]),
                index: i,
                label: l10n.translate(listed[i].labelKey),
                shown: layout.shows(listed[i]),
                onToggle: () => layout.toggled(listed[i]).store(),
              ),
            ),
            maxWidth: _maxWidth,
          ),
        ),
      );
    },
  );
}

class _SectionRow extends StatelessWidget {
  final int index;
  final String label;
  final bool shown;
  final VoidCallback onToggle;

  const _SectionRow({
    super.key,
    required this.index,
    required this.label,
    required this.shown,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppConstants.cardRadius);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: c.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onToggle,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Tooltip(
                    message: LocalizationService().translate(
                      'profile_edit_reorder',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.sans(
                      color: shown ? c.text : c.textMuted,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: shown,
                  onChanged: (_) => onToggle(),
                  activeTrackColor: c.accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
