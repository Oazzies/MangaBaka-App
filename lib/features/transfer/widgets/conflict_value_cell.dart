import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// One of the values a field can keep.
class ConflictValueCell extends StatelessWidget {
  final String text;
  final Color fill;
  final Color onFill;
  final bool isChosen;
  final bool isPassedOver;
  final VoidCallback onTap;

  const ConflictValueCell({
    super.key,
    required this.text,
    required this.fill,
    required this.onFill,
    required this.isChosen,
    required this.isPassedOver,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: isChosen,
      child: MbTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.emphasized,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: isChosen ? fill : c.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    color: isChosen
                        ? onFill
                        : isPassedOver
                        ? c.textMuted
                        : c.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AnimatedScale(
                scale: isChosen ? 1 : 0,
                duration: AppMotion.base,
                curve: AppMotion.overshoot,
                child: Icon(Icons.check_rounded, size: 16, color: onFill),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
