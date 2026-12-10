import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';

/// An image in someone else's markdown: their alt text until tapped, since it can come from any
/// host, track who looked, and is not covered by the content filters.
class TapToLoadImage extends StatefulWidget {
  final Uri uri;
  final String? alt;

  const TapToLoadImage({super.key, required this.uri, this.alt});

  static Widget builder(Uri uri, String? title, String? alt) =>
      TapToLoadImage(uri: uri, alt: alt);

  @override
  State<TapToLoadImage> createState() => _TapToLoadImageState();
}

class _TapToLoadImageState extends State<TapToLoadImage> {
  bool _load = false;

  bool get _fromWeb =>
      widget.uri.scheme == 'https' || widget.uri.scheme == 'http';

  @override
  Widget build(BuildContext context) {
    if (_load || !_fromWeb) {
      return ProfileBioImage(uri: widget.uri, alt: widget.alt);
    }
    final c = context.colors;
    final alt = widget.alt?.trim() ?? '';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => setState(() => _load = true),
        borderRadius: BorderRadius.circular(AppConstants.denseRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppConstants.denseRadius),
            border: Border.all(color: c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.image_outlined, size: 18, color: c.textMuted),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  alt.isEmpty
                      ? LocalizationService().translate('profile_load_image')
                      : alt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(color: c.textMuted, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
