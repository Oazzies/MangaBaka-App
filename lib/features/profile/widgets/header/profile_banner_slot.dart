import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

/// Always a 4:1 box, so a banner that loads late, fails, or is filtered out never moves the page.
/// On a short viewport (a phone on its side) it is cut down to [maxViewportShare] of the height.
class ProfileBannerSlot extends StatelessWidget {
  static const double aspectRatio = 4;
  static const double maxViewportShare = 0.3;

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
      child: _CappedBannerBox(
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

/// Reads the viewport on its own, so a window resize relayouts the box without rebuilding the image.
class _CappedBannerBox extends StatelessWidget {
  final Widget child;

  const _CappedBannerBox({required this.child});

  @override
  Widget build(BuildContext context) {
    final cap =
        MediaQuery.heightOf(context) * ProfileBannerSlot.maxViewportShare;
    return CustomSingleChildLayout(delegate: _BannerSize(cap), child: child);
  }
}

class _BannerSize extends SingleChildLayoutDelegate {
  final double cap;

  const _BannerSize(this.cap);

  @override
  Size getSize(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = math.min(width / ProfileBannerSlot.aspectRatio, cap);
    return constraints.constrain(Size(width, height));
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(getSize(constraints));

  @override
  bool shouldRelayout(_BannerSize oldDelegate) => oldDelegate.cap != cap;
}
