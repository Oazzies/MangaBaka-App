import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

class ProfileUser {
  final String username;
  final String? displayName;
  final String? avatarUrl;

  const ProfileUser({required this.username, this.displayName, this.avatarUrl});

  factory ProfileUser.fromJson(Map<String, dynamic> json) => ProfileUser(
    username: json['username']?.toString() ?? '',
    displayName: _nonEmpty(json['display_name']),
    avatarUrl: _nonEmpty(json['avatar_url']),
  );

  /// `GET /v2/my/profile` carries no user, so your own header reads the session's.
  factory ProfileUser.fromSession(MbProfile profile) => ProfileUser(
    username: profile.preferredUsername?.trim() ?? '',
    displayName: _nonEmpty(profile.nickname),
    avatarUrl: _nonEmpty(profile.avatarUrl),
  );

  String get shownName => displayName ?? username;
}

/// The `profile` object shared by `GET /v2/my/profile` and a user's public profile.
class ProfileDetails {
  /// Markdown source.
  final String? bio;
  final List<String> links;
  final ProfileBanner? banner;
  final ProfileBannerFrame bannerFrame;

  const ProfileDetails({
    this.bio,
    this.links = const [],
    this.banner,
    this.bannerFrame = ProfileBannerFrame.centered,
  });

  static const empty = ProfileDetails();

  factory ProfileDetails.fromJson(Map<String, dynamic> json) {
    final links = json['links'];
    return ProfileDetails(
      bio: _nonEmpty(json['bio']),
      links: links is List
          ? [
              for (final l in links)
                if (l is String && l.trim().isNotEmpty) l.trim(),
            ]
          : const [],
      banner: ProfileBanner.fromJson(json['banner']),
      bannerFrame: ProfileBannerFrame.fromJson(json['banner_frame']),
    );
  }
}

enum ProfileLayoutMode {
  /// Blocks the server picked from the library, until the owner saves a layout.
  dynamic,
  custom;

  static ProfileLayoutMode fromJson(Object? value) =>
      value == 'custom' ? custom : dynamic;
}

/// `GET /v2/users/{username}/profile`. [blocks] stay raw for the block renderer.
class PublicProfile {
  final ProfileUser user;
  final ProfileDetails details;
  final ProfileLayoutMode layoutMode;
  final List<Map<String, dynamic>> blocks;

  const PublicProfile({
    required this.user,
    required this.details,
    this.layoutMode = ProfileLayoutMode.dynamic,
    this.blocks = const [],
  });

  factory PublicProfile.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final profile = json['profile'];
    final blocks = json['blocks'];
    if (user is! Map) throw const FormatException('profile without user');
    return PublicProfile(
      user: ProfileUser.fromJson(user.cast<String, dynamic>()),
      details: profile is Map
          ? ProfileDetails.fromJson(profile.cast<String, dynamic>())
          : ProfileDetails.empty,
      layoutMode: ProfileLayoutMode.fromJson(json['layout_mode']),
      blocks: blocks is List
          ? [
              for (final b in blocks)
                if (b is Map) b.cast<String, dynamic>(),
            ]
          : const [],
    );
  }
}

String? _nonEmpty(Object? value) {
  final s = value?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}
