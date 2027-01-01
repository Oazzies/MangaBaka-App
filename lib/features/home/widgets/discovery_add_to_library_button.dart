import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pressable.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

/// The dropdown only changes the label; the state applies when the main button is pressed.
class DiscoveryAddToLibraryButton extends StatelessWidget {
  final String selectedState;
  final List<String> states;
  final ValueChanged<String> onStateSelected;
  final VoidCallback? onAdd;
  final bool busy;
  final bool expand;

  const DiscoveryAddToLibraryButton({
    super.key,
    required this.selectedState,
    required this.states,
    required this.onStateSelected,
    required this.onAdd,
    this.busy = false,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final enabled = onAdd != null && !busy;
    final bg = enabled
        ? context.colors.accent
        : context.colors.accent.withValues(alpha: 0.35);
    final fg = context.colors.onAccent;

    const end = Radius.circular(AppConstants.pillRadius);

    final addSection = MbPressable(
      onPressed: onAdd,
      busy: busy,
      fill: bg,
      ringInset: 3,
      borderRadius: const BorderRadius.horizontal(left: end),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy) MbSpinner(size: 16, strokeWidth: 2, color: fg),
            if (busy) const SizedBox(width: 10),
            Flexible(
              child: Text(
                '+ ${l10n.translate(selectedState)}'.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(color: fg, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );

    final menuSection = Shortcuts(
      shortcuts: MbPressable.shortcuts,
      child: PopupMenuButton<String>(
        tooltip: l10n.translate('import_add_as'),
        color: context.colors.surface,
        padding: EdgeInsets.zero,
        onSelected: onStateSelected,
        // Empty opens nothing. Switched off, it would hand the keyboard to the add button.
        itemBuilder: (context) => [
          if (!busy)
            for (final state in states)
              PopupMenuItem(
                value: state,
                child: Text(
                  l10n.translate(state),
                  style: AppTypography.sans(color: context.colors.text),
                ),
              ),
        ],
        child: FocusRing(
          borderRadius: const BorderRadius.horizontal(right: end),
          fill: bg,
          inset: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
            child: Icon(Icons.arrow_drop_down_rounded, size: 22, color: fg),
          ),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      child: ColoredBox(
        color: bg,
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (expand) Expanded(child: addSection) else addSection,
            Container(width: 1, height: 24, color: fg.withValues(alpha: 0.3)),
            menuSection,
          ],
        ),
      ),
    );
  }
}
