import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class SeriesDetailErrorBanner extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const SeriesDetailErrorBanner({
    super.key,
    required this.error,
    required this.onRetry,
  });

  static bool _isContentFiltered(Object? e) =>
      e is ApiException && e.code == 'CONTENT_FILTERED';

  /// Retrying a missing or filtered series gives the same answer.
  static bool isRetryable(Object? e) =>
      !_isContentFiltered(e) && !(e is ApiException && e.statusCode == 404);

  static String messageFor(Object? e, LocalizationService l10n) {
    if (_isContentFiltered(e)) return l10n.translate('error_content_filtered');
    return e == null
        ? l10n.translate('failed_to_load')
        : ErrorMessages.describe(e, l10n);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return SliverToBoxAdapter(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.colors.error.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: context.colors.error.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: context.colors.error,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      messageFor(error, l10n),
                      style: AppTypography.sans(
                        color: context.colors.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (isRetryable(error))
                    TextButton(
                      onPressed: onRetry,
                      child: Text(
                        l10n.translate('retry'),
                        style: AppTypography.sans(
                          color: context.colors.error,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
