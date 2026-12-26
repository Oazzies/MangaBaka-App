import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';
import 'package:mangabaka_app/features/series/widgets/chip.dart';

final Map<String, String> _imageHeaders = {
  'User-Agent': AppConstants.userAgent,
};

class WidgetUtils {
  static Widget responsiveConstraint(Widget child, {double maxWidth = 800}) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }

  static Widget tooltip({required String message, required Widget child}) {
    return AppTooltip(message: message, child: child);
  }

  static bool isRatingBlurred(String contentRating) => SettingsManager()
      .blurredContentRatings
      .contains(contentRating.toLowerCase());

  /// Rounded up to a 64px step so a window resize doesn't re-decode every cover each frame.
  static int decodeWidth(BuildContext context, double logicalWidth) {
    const step = 64;
    final px = (logicalWidth * MediaQuery.devicePixelRatioOf(context)).ceil();
    return ((px + step - 1) ~/ step) * step;
  }

  static final Map<String, int> _decodeWidths = {};

  static int? shownDecodeWidth(String url, {int atLeast = 256}) {
    final w = _decodeWidths[url];
    return w != null && w >= atLeast ? w : null;
  }

  /// Tests have no network and no image cache plugin.
  @visibleForTesting
  static ImageProvider Function(String url)? debugImageProvider;

  /// The provider [networkImage] shows, so an image loaded ahead is the one it finds in the cache.
  static ImageProvider imageProvider(String url, {int? memCacheWidth}) {
    if (debugImageProvider case final fake?) return fake(url);
    final ImageProvider image = url.startsWith('assets/')
        ? AssetImage(url)
        : CachedNetworkImageProvider(url, headers: _imageHeaders);
    return ResizeImage.resizeIfNeeded(memCacheWidth, null, image);
  }

  static Widget networkImage({
    required String url,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? placeholder,
    Widget? errorWidget,
    int? memCacheWidth,
    int? memCacheHeight,
    bool blurred = false,
    double opacity = 1,
    Duration fadeIn = const Duration(milliseconds: 140),
  }) {
    if (memCacheWidth != null && url.isNotEmpty) {
      if (_decodeWidths.length > 600) _decodeWidths.clear();
      _decodeWidths[url] = memCacheWidth;
    }
    if (url.isEmpty) {
      final iconSize = (width != null && width.isFinite) ? width : 24.0;
      return errorWidget ?? _BrokenImageIcon(size: iconSize, opacity: opacity);
    }
    // Modulating by white at this alpha fades like an Opacity widget without its layer.
    final tint = opacity < 1
        ? FixedColors.onImage.withValues(alpha: opacity)
        : null;

    final Widget image = url.startsWith('assets/')
        ? Image.asset(
            url,
            width: width,
            height: height,
            fit: fit,
            color: tint,
            colorBlendMode: BlendMode.modulate,
            errorBuilder: (context, error, stackTrace) {
              final iconSize = (width != null && width.isFinite) ? width : 24.0;
              return errorWidget ??
                  _BrokenImageIcon(size: iconSize, opacity: opacity);
            },
          )
        : CachedNetworkImage(
            imageUrl: url,
            httpHeaders: _imageHeaders,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: memCacheWidth,
            memCacheHeight: memCacheHeight,
            color: tint,
            colorBlendMode: BlendMode.modulate,
            placeholder: (context, url) =>
                placeholder ?? _ImagePlaceholder(opacity: opacity),
            errorWidget: (context, url, error) {
              LoggingService.logger.warning('Image load failed: $url — $error');
              final iconSize = (width != null && width.isFinite) ? width : 24.0;
              return errorWidget ??
                  _BrokenImageIcon(size: iconSize, opacity: opacity);
            },
            fadeOutDuration: Duration.zero,
            filterQuality: FilterQuality.medium,
            fadeInDuration: fadeIn,
          );

    if (!blurred) return image;

    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: image,
    );
  }

  static Widget chipWrap(
    String label,
    List<String> items, {
    Color? color,
    Function(String)? onChipTap,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _SectionLabel(label),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: items
              .map(
                (e) => ChipBase(
                  backgroundColor: color,
                  label: SelectableText(e),
                  onTap: onChipTap != null ? () => onChipTap(e) : null,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  static Widget linkList(List<dynamic> links) {
    if (links.isEmpty) return const SizedBox.shrink();
    final chips = links
        .map(HoverableLinkChip.fromDynamic)
        .whereType<Widget>()
        .toList();
    if (chips.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _SectionLabel(
            LocalizationService().translate('publisher_links'),
          ),
        ),
        Wrap(spacing: 12, runSpacing: 12, children: chips),
        const SizedBox(height: 16),
      ],
    );
  }
}

class AppTooltip extends StatelessWidget {
  final String message;
  final Widget child;

  const AppTooltip({super.key, required this.message, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) {
        if (!SettingsManager().showTooltips) return child;
        return Tooltip(message: message, child: child);
      },
    );
  }
}

class _BrokenImageIcon extends StatelessWidget {
  final double size;
  final double opacity;
  const _BrokenImageIcon({required this.size, this.opacity = 1});

  @override
  Widget build(BuildContext context) => Icon(
    Icons.broken_image,
    size: size,
    color: _faded(context.colors.textMuted, opacity),
  );
}

class _ImagePlaceholder extends StatelessWidget {
  final double opacity;
  const _ImagePlaceholder({this.opacity = 1});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: _faded(context.colors.surface, opacity));
}

Color _faded(Color color, double opacity) =>
    opacity < 1 ? color.withValues(alpha: color.a * opacity) : color;

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AppTypography.displayLabel(
      color: context.colors.textMuted,
      fontSize: 11.5,
    ),
  );
}
