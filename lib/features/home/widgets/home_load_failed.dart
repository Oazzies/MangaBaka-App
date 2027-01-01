import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';

/// Stands in a section's place when it has nothing to show because its load failed.
class HomeLoadFailed extends StatelessWidget {
  final VoidCallback onRetry;

  const HomeLoadFailed({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.translate('failed_to_load'),
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            MbSecondaryButton(
              label: l10n.translate('retry'),
              icon: Icons.refresh_rounded,
              expand: false,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
