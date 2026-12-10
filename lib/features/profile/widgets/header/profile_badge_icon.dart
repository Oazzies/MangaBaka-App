import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';

/// Hover on desktop, long-press on touch: the label and description are the badge's only text.
class ProfileBadgeIcon extends StatelessWidget {
  final ProfileBadge badge;
  final double size;

  const ProfileBadgeIcon({super.key, required this.badge, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = SizedBox.square(dimension: size);
    return Tooltip(
      richMessage: TextSpan(
        children: [
          TextSpan(
            text: badge.label,
            style: AppTypography.sans(
              color: c.text,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (badge.description.isNotEmpty)
            TextSpan(
              text: '\n${badge.description}',
              style: AppTypography.sans(color: c.textMuted, fontSize: 12.5),
            ),
        ],
      ),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Semantics(
        label: badge.label,
        child: SvgPicture.network(
          badge.imageFor(c.brightness),
          width: size,
          height: size,
          headers: {'User-Agent': AppConstants.userAgent},
          placeholderBuilder: (_) => box,
          errorBuilder: (_, _, _) => box,
        ),
      ),
    );
  }
}
