import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';

/// A block type you can add, with the JSON schema of its `config`.
class ProfileBlockType {
  final String key;
  final int version;
  final Map<String, dynamic> configSchema;

  const ProfileBlockType({
    required this.key,
    required this.version,
    this.configSchema = const {},
  });

  static ProfileBlockType? tryParse(Object? json) {
    if (json is! Map || json['key'] is! String) return null;
    final schema = json['config_schema'];
    return ProfileBlockType(
      key: json['key'] as String,
      version: json['version'] is num ? (json['version'] as num).toInt() : 1,
      configSchema: schema is Map ? schema.cast<String, dynamic>() : const {},
    );
  }
}

/// `GET /v2/my/profile/blocks`: your blocks as visitors see them plus the ones they do not see
/// yet, the saved [layout] (raw, as `PATCH /v2/my/profile` takes it) and the block [catalog].
class MyProfileBlocks {
  final ProfileLayoutMode layoutMode;
  final List<ProfileBlock> blocks;
  final List<Map<String, dynamic>> layout;
  final List<ProfileBlockType> catalog;

  const MyProfileBlocks({
    this.layoutMode = ProfileLayoutMode.dynamic,
    this.blocks = const [],
    this.layout = const [],
    this.catalog = const [],
  });

  factory MyProfileBlocks.fromJson(Map<String, dynamic> json) {
    final layout = json['layout'];
    final catalog = json['catalog'];
    return MyProfileBlocks(
      layoutMode: ProfileLayoutMode.fromJson(json['layout_mode']),
      blocks: ProfileBlock.listFrom(json['blocks']),
      layout: [
        if (layout is List)
          for (final b in layout)
            if (b is Map) b.cast<String, dynamic>(),
      ],
      catalog: [
        if (catalog is List)
          for (final t in catalog) ?ProfileBlockType.tryParse(t),
      ],
    );
  }
}
