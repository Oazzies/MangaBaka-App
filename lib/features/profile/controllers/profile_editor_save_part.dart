part of 'profile_editor_controller.dart';

Map<String, dynamic> _patchBody(ProfileEditorController c) {
  final saved = c._details;
  final body = <String, dynamic>{};
  final bio = c.bio.text.trim();
  if (bio != (saved.bio ?? '')) body['bio'] = bio.isEmpty ? null : bio;
  final links = ProfileEditRules.cleanLinks(c._links.map((l) => l.text));
  if (!ProfileLayoutDraft.sameJson(links, saved.links)) body['links'] = links;
  if (c._banner case PickBanner(image: SeriesCover(:final int id))) {
    body['banner_image_id'] = id;
  }
  if (c.bannerIsUpload && c._bannerSeries.id != c._savedUploadSeries.id) {
    body['banner_series_id'] = c._bannerSeries.id;
  }
  if (c.hasBanner && c._frame != saved.bannerFrame) {
    body['banner_frame'] = c._frame.toJson();
  }
  if (c._automaticLayout) {
    if (c._blocks.layoutMode == ProfileLayoutMode.custom) body['layout'] = null;
  } else if (c._layout.changed) {
    body['layout'] = c._layout.toJson();
  }
  return body;
}

/// Each step that succeeds becomes the saved state, so a later failure retries only the rest.
Future<ProfileDetails> _save(ProfileEditorController c) async {
  if (c._saving) return c._details;
  c._saving = true;
  c._changed();
  try {
    var wroteBanner = false;
    switch (c._banner) {
      case RemoveBanner():
        await c._api.deleteBanner();
        c._details = c._details.withBanner(null);
        wroteBanner = true;
      case UploadBanner(:final upload):
        final banner = await c._api.uploadBanner(upload);
        c._details = c._details.withBanner(banner);
        wroteBanner = true;
      case KeepBanner() || PickBanner():
        break;
    }
    if (wroteBanner) {
      c._wrote = true;
      c._banner = const KeepBanner();
    }
    final body = c.patchBody();
    if (body.isNotEmpty) {
      final sentBio = c.bio.text;
      final saved = await c._api.updateProfile(body);
      c._wrote = true;
      if (c._disposed) return saved;
      final layout = body['layout'] as List<Map<String, dynamic>>?;
      final automatic = body.containsKey('layout') && layout == null;
      c._details = saved;
      c._banner = const KeepBanner();
      c._frame = saved.bannerFrame;
      if (automatic) {
        await _reloadBlocksAfterSave(c);
      } else if (layout != null) {
        c._layout.markSaved(layout);
        c._problems = null;
        c._blocks = MyProfileBlocks(
          layoutMode: ProfileLayoutMode.custom,
          blocks: c._blocks.blocks,
          layout: layout,
          catalog: c._blocks.catalog,
        );
      }
      if (c.bio.text == sentBio) c.bio.text = saved.bio ?? '';
    } else if (wroteBanner) {
      try {
        c._details = await c._api.fetchMine();
      } catch (e, st) {
        LoggingService.logger.warning('Re-reading the profile failed', e, st);
      }
    }
    if (c._disposed) return c._details;
    c._bannerSeries = c._savedUploadSeries;
    return c._details;
  } finally {
    c._saving = false;
    if (!c._disposed) c._changed();
  }
}

Future<void> _reloadBlocksAfterSave(ProfileEditorController c) async {
  try {
    c._setBlocks(await c._api.fetchMyBlocks());
  } catch (e, st) {
    LoggingService.logger.warning('Re-reading the layout failed', e, st);
    c._automaticLayout = false;
    c._layout.markSaved();
    c._problems = null;
  }
}
