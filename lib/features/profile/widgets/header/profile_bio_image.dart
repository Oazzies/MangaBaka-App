import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';

/// An image in someone's bio: decoded at the column's width, never at the file's, and only
/// from the web, since the default builder would also open `file:`, `data:` and asset paths.
class ProfileBioImage extends StatelessWidget {
  static const double maxHeight = 320;
  static const double _widthStep = 160;

  final Uri uri;
  final String? alt;

  const ProfileBioImage({super.key, required this.uri, this.alt});

  static Widget builder(Uri uri, String? title, String? alt) =>
      ProfileBioImage(uri: uri, alt: alt);

  @override
  Widget build(BuildContext context) {
    final label = alt?.trim() ?? '';
    final fallback = label.isEmpty
        ? const SizedBox.shrink()
        : Text(
            label,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 13.5,
            ),
          );
    if (uri.scheme != 'https' && uri.scheme != 'http') return fallback;
    return DerivedLayoutBuilder<double>(
      derive: (constraints) => constraints.maxWidth.isFinite
          ? (constraints.maxWidth / _widthStep).ceil() * _widthStep
          : 4 * _widthStep,
      builder: (context, width) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: maxHeight),
        child: WidgetUtils.networkImage(
          url: uri.toString(),
          fit: BoxFit.contain,
          memCacheWidth: WidgetUtils.decodeWidth(context, width),
          placeholder: const SizedBox.shrink(),
          errorWidget: fallback,
        ),
      ),
    );
  }
}
