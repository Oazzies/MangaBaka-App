import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';

/// Only on your own page: a block visitors do not see, and the server's reason why, or a block
/// this app cannot read yet.
class ProfileUnreadyBlock extends StatelessWidget {
  static const Set<String> _namedKeys = {
    'stats_overview',
    'activity_heatmap',
    'activity_feed',
    'library_row',
    'text',
    'stack',
    'split',
  };

  final ProfileBlock block;
  final ProfileBlockOptions options;

  const ProfileUnreadyBlock({
    super.key,
    required this.block,
    required this.options,
  });

  static String? labelFor(ProfileBlock block, LocalizationService l10n) =>
      block.title ??
      (_namedKeys.contains(block.key)
          ? l10n.translate('profile_block_${block.key}')
          : null);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final label = labelFor(block, l10n);
    final message = block.isSupported
        ? block.stateDescription ?? ''
        : l10n.translate('profile_block_unsupported');
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: options.rails.gutter),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppConstants.largeRadius),
          border: Border.all(color: c.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.visibility_off_outlined, size: 18, color: c.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null)
                    Text(
                      label.toUpperCase(),
                      style: AppTypography.displayLabel(
                        color: c.text,
                        fontSize: 12,
                      ),
                    ),
                  if (label != null) const SizedBox(height: 4),
                  Text(
                    message,
                    style: AppTypography.sans(color: c.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
