import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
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
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';

class ProfileHeader extends StatelessWidget {
  static const double _roomyFrom = 600;
  static const double _tallFrom = 500;

  final ProfileUser user;
  final ProfileDetails? details;
  final List<ProfileBadge> badges;
  final String? role;
  final Widget? actions;

  /// Inside a card with these corners: banner flush with its top, text inset from its edges.
  final double? cardRadius;

  /// See [ProfileBio.imageBuilder].
  final MarkdownImageBuilder bioImageBuilder;

  const ProfileHeader({
    super.key,
    required this.user,
    this.details,
    this.badges = const [],
    this.role,
    this.actions,
    this.cardRadius,
    this.bioImageBuilder = ProfileBioImage.builder,
  });

  @override
  Widget build(BuildContext context) {
    return _TallViewport(
      from: _tallFrom,
      builder: (context, tall) => DerivedLayoutBuilder<bool>(
        derive: (constraints) => tall && constraints.maxWidth >= _roomyFrom,
        builder: (context, roomy) => _build(context, roomy),
      ),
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
        if (bio == null)
          const SizedBox.shrink()
        else
          Padding(
            padding: EdgeInsets.fromLTRB(inset, roomy ? 18 : 14, inset, 0),
            child: ProfileBio(
              bio: bio,
              fadeColor: inCard ? c.surface : null,
              imageBuilder: bioImageBuilder,
            ),
          ),
        if (links.isEmpty)
          const SizedBox.shrink()
        else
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
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.display(
                color: c.text,
                fontSize: roomy ? 30 : 22,
              ),
            ),
            for (final badge in badges)
              ProfileBadgeIcon(badge: badge, size: roomy ? 24 : 20),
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

/// Rebuilds [builder] only when the viewport crosses [from], not on every resize frame.
class _TallViewport extends StatefulWidget {
  final double from;
  final Widget Function(BuildContext context, bool tall) builder;

  const _TallViewport({required this.from, required this.builder});

  @override
  State<_TallViewport> createState() => _TallViewportState();
}

class _TallViewportState extends State<_TallViewport> {
  bool? _tall;
  Widget? _built;

  @override
  void didUpdateWidget(_TallViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    _built = null;
  }

  @override
  Widget build(BuildContext context) {
    final tall = MediaQuery.heightOf(context) >= widget.from;
    if (_built == null || tall != _tall) {
      _tall = tall;
      _built = widget.builder(context, tall);
    }
    return _built!;
  }
}
