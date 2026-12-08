import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';

part 'profile_bio_layout_part.dart';

class ProfileBio extends StatefulWidget {
  static const double collapsedHeight = 92;

  final String bio;

  /// What the collapsed text fades into: the surface the bio sits on.
  final Color? fadeColor;

  const ProfileBio({super.key, required this.bio, this.fadeColor});

  static bool isLong(String bio) =>
      bio.length > 280 || '\n'.allMatches(bio).length > 4;

  @override
  State<ProfileBio> createState() => _ProfileBioState();
}

class _ProfileBioState extends State<ProfileBio> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fade = widget.fadeColor ?? c.background;
    return _BioCollapseLayout(
      collapsedHeight: ProfileBio.collapsedHeight,
      expanded: _expanded,
      content: SeriesNoteMarkdown(
        data: widget.bio.trim(),
        selectable: false,
        imageBuilder: ProfileBioImage.builder,
      ),
      fade: IgnorePointer(
        child: SizedBox(
          height: 32,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [fade.withValues(alpha: 0), fade],
              ),
            ),
          ),
        ),
      ),
      toggle: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                LocalizationService().translate(
                  _expanded ? 'show_less' : 'show_more',
                ),
                style: AppTypography.sans(
                  color: c.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: c.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
