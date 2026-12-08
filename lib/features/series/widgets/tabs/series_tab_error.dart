import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_error_banner.dart';

class SeriesTabError extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const SeriesTabError({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            SeriesDetailErrorBanner.messageFor(error, l10n),
            textAlign: TextAlign.center,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 13,
            ),
          ),
          if (SeriesDetailErrorBanner.isRetryable(error)) ...[
            const SizedBox(height: 10),
            MbSecondaryButton(
              label: l10n.translate('retry'),
              icon: Icons.refresh_rounded,
              expand: false,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
