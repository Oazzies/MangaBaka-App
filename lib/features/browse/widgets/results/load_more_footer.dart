import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';

/// The row after a paged list: a spinner while the next page loads, a retry after it failed.
class LoadMoreFooter extends StatelessWidget {
  final bool loading;
  final bool failed;
  final VoidCallback? onRetry;

  const LoadMoreFooter({
    super.key,
    required this.loading,
    required this.failed,
    this.onRetry,
  });

  static bool isShown({required bool loading, required bool failed}) =>
      loading || failed;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: MbSpinner()),
      );
    }
    if (!failed) return const SizedBox.shrink();
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.translate('load_more_failed'),
            textAlign: TextAlign.center,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          MbSecondaryButton(
            label: l10n.translate('retry'),
            icon: Icons.refresh_rounded,
            expand: false,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
