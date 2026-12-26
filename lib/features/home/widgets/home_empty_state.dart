import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';

/// Home with every section hidden.
class HomeEmptyState extends StatelessWidget {
  final VoidCallback onCustomize;

  const HomeEmptyState({super.key, required this.onCustomize});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
      child: Column(
        children: [
          Text(
            l10n.translate('home_empty'),
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: context.colors.textMuted),
          ),
          const SizedBox(height: 16),
          MbSecondaryButton(
            label: l10n.translate('home_customize'),
            icon: Icons.tune_rounded,
            expand: false,
            onPressed: onCustomize,
          ),
        ],
      ),
    );
  }
}
