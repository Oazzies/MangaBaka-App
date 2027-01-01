import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';

/// Logos vary in aspect ratio, and some are dark on transparent: contain them on a white plate.
class PublisherLogoView extends StatelessWidget {
  final Publisher publisher;
  final double size;

  const PublisherLogoView({super.key, required this.publisher, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final url = publisher.logo?.forWidth(
      WidgetUtils.decodeWidth(context, size - 8),
    );
    final radius = BorderRadius.circular(size <= 40 ? 8 : 12);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: url == null
            ? context.colors.surfaceRaised
            : FixedColors.logoPlate,
        borderRadius: radius,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: url == null ? _initial(context) : _image(context, url),
    );
  }

  Widget _image(BuildContext context, String url) {
    final inner = size - 8;
    // Sized to the box: error and placeholder widgets otherwise lay out at the top-left.
    // They cover the plate up to its edge, so only a logo that loaded has one.
    Widget cover(Widget? child) => SizedBox.square(
      dimension: inner,
      child: OverflowBox(
        minWidth: size,
        maxWidth: size,
        minHeight: size,
        maxHeight: size,
        child: ColoredBox(color: context.colors.surfaceRaised, child: child),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(4),
      child: WidgetUtils.networkImage(
        url: url,
        width: inner,
        height: inner,
        fit: BoxFit.contain,
        memCacheWidth: WidgetUtils.decodeWidth(context, inner),
        placeholder: cover(null),
        errorWidget: cover(_initial(context)),
      ),
    );
  }

  Widget _initial(BuildContext context) {
    final name = publisher.name.trim();
    return Center(
      child: Text(
        name.isEmpty
            ? '?'
            : String.fromCharCode(name.runes.first).toUpperCase(),
        textAlign: TextAlign.center,
        style: AppTypography.display(
          color: context.colors.textMuted,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}
