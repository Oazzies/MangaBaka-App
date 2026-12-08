import 'dart:ui';

enum BadgeState {
  active,
  lapsed;

  static BadgeState fromJson(Object? value) =>
      value == 'lapsed' ? lapsed : active;
}

/// One item of `/v1/my/profile` `badges`, filled only for sessions holding the `badges` scope.
class EarnedBadge {
  final String badge;
  final String tierId;
  final BadgeState state;
  final DateTime? since;

  const EarnedBadge({
    required this.badge,
    required this.tierId,
    this.state = BadgeState.active,
    this.since,
  });

  static EarnedBadge? fromJson(Object? json) {
    if (json is! Map) return null;
    final badge = json['badge']?.toString() ?? '';
    final tierId = json['tier_id']?.toString() ?? '';
    if (badge.isEmpty || tierId.isEmpty) return null;
    return EarnedBadge(
      badge: badge,
      tierId: tierId,
      state: BadgeState.fromJson(json['state']),
      since: DateTime.tryParse(json['since']?.toString() ?? ''),
    );
  }

  static List<EarnedBadge> listFromJson(Object? json) => json is List
      ? json.map(EarnedBadge.fromJson).whereType<EarnedBadge>().toList()
      : const [];

  Map<String, dynamic> toJson() => {
    'badge': badge,
    'tier_id': tierId,
    'state': state.name,
    'since': since?.toIso8601String(),
  };
}

class BadgeArt {
  final String light;
  final String dark;

  const BadgeArt({required this.light, required this.dark});

  static BadgeArt? fromJson(Object? json) {
    if (json is! Map) return null;
    final light = json['light']?.toString() ?? '';
    final dark = json['dark']?.toString() ?? '';
    if (light.isEmpty && dark.isEmpty) return null;
    return BadgeArt(
      light: light.isEmpty ? dark : light,
      dark: dark.isEmpty ? light : dark,
    );
  }

  /// The art drawn for a theme of [brightness]: dark art sits on dark themes.
  String forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

class BadgeTier {
  final String id;
  final int threshold;
  final String label;
  final String description;
  final BadgeArt image;
  final BadgeArt lapsedImage;

  const BadgeTier({
    required this.id,
    this.threshold = 0,
    required this.label,
    required this.description,
    required this.image,
    required this.lapsedImage,
  });

  static BadgeTier? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id']?.toString() ?? '';
    final image = BadgeArt.fromJson(json['image']);
    if (id.isEmpty || image == null) return null;
    final threshold = json['threshold'];
    return BadgeTier(
      id: id,
      threshold: threshold is num ? threshold.toInt() : 0,
      label: json['label']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      image: image,
      lapsedImage: BadgeArt.fromJson(json['lapsed_image']) ?? image,
    );
  }
}

/// One entry of the public `GET /v2/badges` catalog.
class BadgeDefinition {
  final String badge;
  final String label;
  final String description;
  final List<BadgeTier> tiers;

  const BadgeDefinition({
    required this.badge,
    required this.label,
    required this.description,
    required this.tiers,
  });

  static BadgeDefinition? fromJson(Map<String, dynamic> json) {
    final badge = json['badge']?.toString() ?? '';
    if (badge.isEmpty) return null;
    final tiers = json['tiers'];
    return BadgeDefinition(
      badge: badge,
      label: json['label']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      tiers: tiers is List
          ? tiers.map(BadgeTier.fromJson).whereType<BadgeTier>().toList()
          : const [],
    );
  }

  BadgeTier? tier(String id) => tiers.where((t) => t.id == id).firstOrNull;
}

/// An earned badge matched to its catalog artwork and copy.
class ProfileBadge {
  final BadgeDefinition definition;
  final BadgeTier tier;
  final EarnedBadge earned;

  const ProfileBadge({
    required this.definition,
    required this.tier,
    required this.earned,
  });

  bool get lapsed => earned.state == BadgeState.lapsed;

  String imageFor(Brightness brightness) =>
      (lapsed ? tier.lapsedImage : tier.image).forBrightness(brightness);

  /// The badge's name, plus the tier's when the tier names a level of it.
  String get label {
    final name = definition.label.isNotEmpty ? definition.label : tier.label;
    final level = tier.label;
    if (level.isEmpty || level == name || definition.tiers.length < 2) {
      return name;
    }
    return '$name · $level';
  }

  String get description =>
      tier.description.isNotEmpty ? tier.description : definition.description;

  /// Earned badges the catalog cannot draw are dropped.
  static List<ProfileBadge> resolve(
    List<EarnedBadge> earned,
    List<BadgeDefinition> catalog,
  ) {
    final byKey = {for (final d in catalog) d.badge: d};
    return [
      for (final e in earned)
        if (byKey[e.badge] case final d?)
          if (d.tier(e.tierId) case final t?)
            ProfileBadge(definition: d, tier: t, earned: e),
    ];
  }
}
