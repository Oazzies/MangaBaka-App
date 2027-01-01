import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class StatisticsSection extends StatelessWidget {
  final String title;
  final Widget child;

  /// On a surface of its own, for content that brings none.
  final bool card;

  const StatisticsSection({
    super.key,
    required this.title,
    required this.child,
    this.card = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          style: AppTypography.display(
            color: context.colors.text,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        if (card)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: BorderRadius.circular(AppConstants.largeRadius),
            ),
            child: child,
          )
        else
          child,
      ],
    );
  }
}

/// A name and its count, with a bar for its [share] of the largest.
class StatisticBarRow extends StatelessWidget {
  final String name;
  final String label;
  final double share;
  final VoidCallback onTap;

  const StatisticBarRow({
    super.key,
    required this.name,
    required this.label,
    required this.share,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: context.colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: AppTypography.sans(
                    color: context.colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 6,
                backgroundColor: context.colors.surfaceRaised,
                valueColor: AlwaysStoppedAnimation(context.colors.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
