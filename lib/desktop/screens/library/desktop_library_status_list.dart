import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/status_icons.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/number_utils.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';

class DesktopLibraryStatusList extends StatelessWidget {
  /// The row for every status at once.
  final String allKey;
  final String selected;
  final Map<String, int> counts;
  final int total;
  final ValueChanged<String> onSelected;

  const DesktopLibraryStatusList({
    super.key,
    required this.allKey,
    required this.selected,
    required this.counts,
    required this.total,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            l10n.translate('status').toUpperCase(),
            style: AppTypography.display(
              color: context.colors.text,
              fontSize: 17,
            ),
          ),
        ),
        _StatusRow(
          label: l10n.translate('all'),
          color: context.colors.textMuted,
          icon: Icons.apps_rounded,
          count: total,
          selected: selected == allKey,
          onTap: () => onSelected(allKey),
        ),
        for (final tab in LibraryScreenConstants.tabs)
          _StatusRow(
            label: l10n.translate(tab.key),
            color: context.colors.forState(tab.key),
            icon: StatusIcons.forState(tab.key),
            count: counts[tab.key] ?? 0,
            selected: selected == tab.key,
            onTap: () => onSelected(tab.key),
          ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _StatusRow({
    required this.label,
    required this.color,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DesktopHoverSurface(
        onTap: onTap,
        selected: selected,
        selectedColor: context.colors.surfaceRaised,
        hoverColor: context.colors.surface,
        borderRadius: BorderRadius.circular(10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: selected
                      ? context.colors.text
                      : context.colors.text.withValues(alpha: 0.85),
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            Text(
              NumberUtils.formatCount(count),
              style: AppTypography.sans(
                color: selected ? color : context.colors.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
