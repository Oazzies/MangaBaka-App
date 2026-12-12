import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';

class ProfileAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;

  /// The colour behind the avatar, drawn as a ring where it overlaps the banner.
  final Color ringColor;

  const ProfileAvatar({
    super.key,
    required this.url,
    required this.name,
    required this.size,
    required this.ringColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ring = (size / 24).clamp(3.0, 5.0);
    final initial = Center(
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: AppTypography.display(color: c.onAccent, fontSize: size * 0.45),
      ),
    );
    final image = url;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(color: ringColor, shape: BoxShape.circle),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
        child: ClipOval(
          child: image == null || image.isEmpty
              ? initial
              : WidgetUtils.networkImage(
                  url: image,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  memCacheWidth: WidgetUtils.decodeWidth(context, size),
                  placeholder: const SizedBox.shrink(),
                  errorWidget: initial,
                ),
        ),
      ),
    );
  }
}
