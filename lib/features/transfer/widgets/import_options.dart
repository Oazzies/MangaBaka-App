import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_dropdown.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_lists_sheet.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// What applies to the whole import: statuses and lists.
class ImportOptions extends StatelessWidget {
  final ImportReview review;

  const ImportOptions({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final lists = [
      if (review.useFileLists && review.hasFileLists)
        TransferLabels.tr('transfer_lists_from_file'),
      ...review.lists,
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (review.hasFileStates)
          _OptionPill(
            key: const ValueKey('transfer_file_states'),
            icon: Icons.bookmark_border_rounded,
            label: TransferLabels.tr('transfer_states_from_file'),
            isActive: review.useFileStates,
            onTap: () => review.useFileStates = !review.useFileStates,
          ),
        if (review.withoutState > 0)
          MbDropdown<String>(
            key: const ValueKey('transfer_add_as'),
            label: TransferLabels.tr('import_add_as'),
            icon: Icons.bookmark_add_outlined,
            value: review.addAs,
            options: [
              for (final tab in LibraryScreenConstants.tabs)
                (tab.key, TransferLabels.tr(tab.key)),
            ],
            onChanged: (state) => review.addAs = state,
          ),
        _OptionPill(
          key: const ValueKey('transfer_lists'),
          icon: Icons.format_list_bulleted_rounded,
          label: lists.isEmpty
              ? TransferLabels.tr('lists_series_placeholder')
              : lists.join(', '),
          isActive: lists.isNotEmpty,
          onTap: () => showImportLists(context, review),
        ),
      ],
    );
  }
}

class _OptionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _OptionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = isActive ? c.onAccent : c.text;
    return Semantics(
      selected: isActive,
      child: MbTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: isActive ? c.accent : c.surfaceRaised,
            borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
