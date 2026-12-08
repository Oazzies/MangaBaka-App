import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';
import 'package:mangabaka_app/core/widgets/beside_or_below.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_avatar.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_badge_icon.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_banner_slot.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio.dart';

/// Banner, avatar, name, badges, bio and links; shared by your profile and other people's.
class ProfileHeader extends StatelessWidget {
  /// Narrower than this the avatar and name shrink to phone size.
  static const double _roomyFrom = 600;

  final ProfileUser user;

  /// Null while loading: the banner slot still holds its place.
  final ProfileDetails? details;
  final List<ProfileBadge> badges;
  final String? role;

  /// Beside the name when it fits, below it otherwise.
  final Widget? actions;

  /// Inside a card with these corners: banner flush with its top, text inset from its edges.
  final double? cardRadius;

  const ProfileHeader({
    super.key,
    required this.user,
    this.details,
    this.badges = const [],
    this.role,
    this.actions,
    this.cardRadius,
  });

  @override
  Widget build(BuildContext context) {
    return DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _roomyFrom,
      builder: (context, roomy) => _build(context, roomy),
    );
  }

  Widget _build(BuildContext context, bool roomy) {
    final c = context.colors;
    final card = cardRadius;
    final inCard = card != null;
    final avatar = roomy ? 104.0 : 76.0;
    final inset = inCard ? (roomy ? 28.0 : 16.0) : 0.0;
    final avatarInset = inCard ? inset : 16.0;
    final radius = Radius.circular(card ?? AppConstants.cardRadius);
    final name = user.shownName.isNotEmpty
        ? user.shownName
        : LocalizationService().translate('your_profile');
    final bio = details?.bio;
    final links = [
      for (final l in details?.links ?? const <String>[])
        ?HoverableLinkChip.fromDynamic(l),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            ProfileBannerSlot(
              banner: details?.banner,
              borderRadius: inCard
                  ? BorderRadius.vertical(top: radius)
                  : BorderRadius.all(radius),
            ),
            Positioned(
              left: avatarInset,
              bottom: -avatar / 2,
              child: ProfileAvatar(
                url: user.avatarUrl,
                name: name,
                size: avatar,
                ringColor: inCard ? c.surface : c.background,
              ),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            avatarInset + avatar + (roomy ? 18 : 12),
            10,
            inset,
            0,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: avatar / 2 - 4),
            child: _identity(context, roomy, name),
          ),
        ),
        if (bio != null)
          Padding(
            padding: EdgeInsets.fromLTRB(inset, roomy ? 18 : 14, inset, 0),
            child: ProfileBio(bio: bio),
          ),
        if (links.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
            child: Wrap(spacing: 10, runSpacing: 10, children: links),
          ),
        if (inCard) SizedBox(height: inset),
      ],
    );
  }

  Widget _identity(BuildContext context, bool roomy, String name) {
    final c = context.colors;
    final shownRole = role;
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(
                  color: c.text,
                  fontSize: roomy ? 30 : 22,
                ),
              ),
            ),
            for (final badge in badges) ...[
              const SizedBox(width: 6),
              ProfileBadgeIcon(badge: badge, size: roomy ? 24 : 20),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            if (user.username.isNotEmpty && user.username != user.shownName)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    '@${user.username}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(color: c.textMuted, fontSize: 14),
                  ),
                ),
              ),
            if (shownRole != null && shownRole.isNotEmpty)
              _RolePill(role: shownRole),
          ],
        ),
      ],
    );
    final trailing = actions;
    if (trailing == null) return names;
    return BesideOrBelow(
      gap: 16,
      minBodyWidth: 200,
      body: names,
      trailing: trailing,
    );
  }
}

class _RolePill extends StatelessWidget {
  final String role;

  const _RolePill({required this.role});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      ),
      child: Text(
        role.toUpperCase(),
        style: AppTypography.displayLabel(
          color: context.colors.textMuted,
          fontSize: 10.5,
        ),
      ),
    );
  }
}
