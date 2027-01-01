import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/banner_crop.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/banner_frame_editor.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/editor_field_style.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';

class ProfileBannerEditor extends StatelessWidget {
  final ProfileEditorController controller;
  final ProfileEditorActions actions;

  const ProfileBannerEditor({
    super.key,
    required this.controller,
    required this.actions,
  });

  ImageProvider? get _image => switch (controller.bannerChange) {
    UploadBanner(:final upload) => MemoryImage(upload.bytes),
    PickBanner(:final image) => CachedNetworkImageProvider(image.url!),
    RemoveBanner() => null,
    KeepBanner() => switch (controller.details.banner) {
      final b? when b.allowedBy(SettingsManager().contentPreferences) =>
        CachedNetworkImageProvider(b.url),
      _ => null,
    },
  };

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final hasBanner = controller.hasBanner;
    final staged = controller.bannerChange is! KeepBanner;
    final series = controller.bannerSeries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorFieldLabel(
          l10n.translate('profile_edit_banner'),
          trailing: staged
              ? TextButton(
                  onPressed: controller.undoBannerChange,
                  child: Text(l10n.translate('profile_edit_banner_undo')),
                )
              : null,
        ),
        BannerFrameEditor(
          image: _image,
          frame: controller.frame,
          onChanged: hasBanner ? controller.setFrame : null,
          borderRadius: BorderRadius.circular(14),
        ),
        if (hasBanner)
          Row(
            children: [
              Icon(Icons.zoom_out_rounded, color: c.textMuted, size: 20),
              Expanded(
                child: Slider(
                  value: controller.frame.zoom.toDouble(),
                  min: BannerCrop.zoomMin.toDouble(),
                  max: BannerCrop.zoomMax.toDouble(),
                  activeColor: c.accent,
                  inactiveColor: c.surfaceRaised,
                  label: l10n.translate('profile_edit_banner_zoom'),
                  onChanged: (z) => controller.setFrame(
                    BannerCrop.clamp(
                      x: controller.frame.x,
                      y: controller.frame.y,
                      zoom: z,
                    ),
                  ),
                ),
              ),
              Icon(Icons.zoom_in_rounded, color: c.textMuted, size: 20),
            ],
          )
        else
          const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MbPill(
              label: l10n.translate('profile_edit_banner_upload'),
              icon: Icons.upload_rounded,
              onTap: () => actions.upload(context),
            ),
            MbPill(
              label: l10n.translate('profile_edit_banner_pick'),
              icon: Icons.image_search_rounded,
              onTap: () => actions.pickImage(context),
            ),
            if (hasBanner)
              MbPill(
                label: l10n.translate('profile_edit_banner_remove'),
                icon: Icons.delete_outline_rounded,
                onTap: () => actions.remove(context),
              ),
          ],
        ),
        if (controller.bannerIsUpload) ...[
          EditorFieldLabel(l10n.translate('profile_edit_banner_series')),
          Row(
            children: [
              Flexible(
                child: MbPill(
                  label:
                      series.title ??
                      l10n.translate('profile_edit_banner_series_pick'),
                  icon: Icons.menu_book_rounded,
                  emphasized: series.id != null,
                  onTap: () => actions.pickBannerSeries(context),
                ),
              ),
              if (series.id != null)
                IconButton(
                  tooltip: l10n.translate('profile_edit_banner_series_clear'),
                  icon: Icon(Icons.close_rounded, color: c.textMuted),
                  onPressed: () => controller.setBannerSeries(null, null),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
