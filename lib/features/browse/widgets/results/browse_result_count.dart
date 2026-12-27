import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class BrowseResultCount extends StatelessWidget {
  final int total;

  final bool isCapped;

  final String typeLabel;

  const BrowseResultCount({
    super.key,
    required this.total,
    required this.isCapped,
    required this.typeLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 12),
      child: Row(
        children: [
          Icon(
            Icons.article_outlined,
            size: 14,
            color: context.colors.textMuted,
          ),
          const SizedBox(width: 6),
          Text(
            '$total${isCapped ? '+' : ''} $typeLabel',
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
