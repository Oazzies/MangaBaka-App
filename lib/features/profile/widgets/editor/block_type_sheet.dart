import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';

IconData blockTypeIcon(String? key) => switch (key) {
  'stats_overview' => Icons.insights_rounded,
  'activity_heatmap' => Icons.grid_on_rounded,
  'activity_feed' => Icons.history_rounded,
  'library_row' => Icons.view_carousel_rounded,
  'text' => Icons.notes_rounded,
  'stack' => Icons.layers_rounded,
  'split' => Icons.view_column_rounded,
  _ => Icons.widgets_outlined,
};

String blockTypeLabel(String? key) {
  final l10n = LocalizationService();
  final unknown = l10n.translate('profile_edit_block_unknown');
  return key == null
      ? unknown
      : l10n.translateOr('profile_block_$key', unknown);
}

Future<ProfileBlockType?> showBlockTypeSheet(
  BuildContext context,
  List<ProfileBlockType> types,
) => showAdaptiveSheet<ProfileBlockType>(
  context: context,
  useSafeArea: true,
  backgroundColor: context.colors.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(AppConstants.largeRadius),
    ),
  ),
  builder: (sheetContext) {
    final c = sheetContext.colors;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              LocalizationService()
                  .translate('profile_edit_add_block')
                  .toUpperCase(),
              style: AppTypography.display(color: c.text, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final type in types)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(blockTypeIcon(type.key), color: c.accent),
                        title: Text(
                          blockTypeLabel(type.key),
                          style: AppTypography.sans(
                            color: c.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () => Navigator.of(sheetContext).pop(type),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  },
);
