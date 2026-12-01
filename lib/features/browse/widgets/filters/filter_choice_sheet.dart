import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';

class FilterChoiceSheet {
  static void show<T>({
    required BuildContext context,
    required String title,
    required List<(T, String)> options,
    required T selected,
    required ValueChanged<T> onSelected,
  }) {
    showAdaptiveSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext dialogContext) {
        return Container(
          decoration: BoxDecoration(
            color: dialogContext.colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 60),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AdaptiveSheetHandle(),
              const SizedBox(height: 24),
              Text(
                title.toUpperCase(),
                style: AppTypography.display(
                  color: dialogContext.colors.text,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 24),
              for (final (index, (value, label)) in options.indexed)
                _ChoiceTile(
                  label: label,
                  isSelected: value == selected,
                  isLast: index == options.length - 1,
                  onTap: () {
                    onSelected(value);
                    Navigator.pop(dialogContext);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isLast;

  const _ChoiceTile({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          border: isLast
              ? null
              : Border(
                  bottom: BorderSide(
                    color: context.colors.surfaceRaised,
                    width: 1,
                  ),
                ),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: AppTypography.sans(
                color: isSelected
                    ? context.colors.text
                    : context.colors.textMuted,
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const Spacer(),
            Icon(
              isSelected ? Icons.check_circle : Icons.circle_outlined,
              color: isSelected
                  ? context.colors.accent
                  : context.colors.border.withValues(alpha: 0.3),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}
