import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';

class DesktopTrendingEmpty extends StatelessWidget {
  /// Given when the last load failed.
  final VoidCallback? onRetry;

  const DesktopTrendingEmpty({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final failed = onRetry != null;
    return DesktopEmptyState(
      icon: Icons.trending_up_rounded,
      message: l10n.translate(failed ? 'failed_to_load' : 'no_results'),
      action: failed
          ? DesktopPillButton(
              label: l10n.translate('retry'),
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            )
          : null,
    );
  }
}
