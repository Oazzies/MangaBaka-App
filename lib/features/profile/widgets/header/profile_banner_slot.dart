import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

/// Always a 4:1 box, so a banner that loads late, fails, or is filtered out never moves the page.
class ProfileBannerSlot extends StatelessWidget {
  static const double aspectRatio = 4;

  /// Requested widths step by this much, so a window resize rarely asks for a new image.
  static const double _widthStep = 320;

  final ProfileBanner? banner;
  final BorderRadius borderRadius;

  const ProfileBannerSlot({
    super.key,
    required this.banner,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(color: context.colors.surfaceRaised);
    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ListenableBuilder(
          listenable: SettingsManager(),
          builder: (context, _) {
            final shown = banner;
            if (shown == null ||
                !shown.allowedBy(SettingsManager().contentPreferences)) {
              return fallback;
            }
            return DerivedLayoutBuilder<double>(
              derive: (constraints) =>
                  (constraints.maxWidth / _widthStep).ceil() * _widthStep,
              builder: (context, width) {
                final px = WidgetUtils.decodeWidth(context, width);
                return WidgetUtils.networkImage(
                  url: shown.sizedUrl(px),
                  fit: BoxFit.cover,
                  memCacheWidth: px,
                  placeholder: fallback,
                  errorWidget: fallback,
                  blurred: WidgetUtils.isRatingBlurred(
                    shown.contentRating ?? '',
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
