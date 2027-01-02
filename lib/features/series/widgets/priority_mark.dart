import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';

extension ReadingPriorityMark on ReadingPriority {
  /// Medium has none: nearly every series holds it.
  IconData? get icon => switch (this) {
    ReadingPriority.low => Icons.keyboard_double_arrow_down_rounded,
    ReadingPriority.medium => null,
    ReadingPriority.high => Icons.keyboard_double_arrow_up_rounded,
  };

  String get _markLabel =>
      LocalizationService().translate('priority_mark_$name');
}

class PriorityTitle extends StatelessWidget {
  final String title;
  final ReadingPriority? priority;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;

  const PriorityTitle({
    super.key,
    required this.title,
    required this.priority,
    required this.style,
    this.maxLines = 1,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final icon = priority?.icon;
    if (icon == null) {
      return Text(
        title,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              // The glyph fills half its box, which would indent the title.
              child: Align(
                widthFactor: 0.6,
                heightFactor: 1,
                child: Icon(
                  icon,
                  size: (style?.fontSize ?? 14) + 2,
                  color: style?.color,
                  semanticLabel: priority!._markLabel,
                ),
              ),
            ),
          ),
          TextSpan(text: title),
        ],
      ),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }
}

class PriorityCoverBadge extends StatelessWidget {
  final ReadingPriority? priority;

  const PriorityCoverBadge({super.key, required this.priority});

  @override
  Widget build(BuildContext context) {
    final icon = priority?.icon;
    if (icon == null) return const SizedBox.shrink();
    return Positioned(
      left: 8,
      bottom: 8,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(
          color: FixedColors.imageBadge,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: FixedColors.imageBadgeShadow,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: 16,
          color: FixedColors.onImage,
          semanticLabel: priority!._markLabel,
        ),
      ),
    );
  }
}
