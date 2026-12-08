import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_draft.dart';

/// New or changed blocks have no server data until saved, so they show as [pending]; text needs none.
List<ProfileBlock> layoutPreview(
  List<LayoutItem> items,
  List<ProfileBlock> saved, {
  required String pending,
}) {
  final byId = {for (final b in saved) b.id: b};
  ProfileBlock? one(LayoutItem item) {
    final known = byId[item.id];
    if (known != null &&
        (item.kept ||
            (known.key == item.key &&
                ProfileLayoutDraft.sameJson(known.config, item.config)))) {
      return known;
    }
    if (item.kept) return null;
    final ready = item.key == 'text';
    return ProfileBlock.tryParse({
      ...item.json,
      'state': ready ? 'ready' : 'unavailable',
      'state_description': ready ? null : pending,
    });
  }

  return [for (final item in items) ?one(item)];
}
