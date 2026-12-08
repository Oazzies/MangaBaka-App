import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';

/// Markdown, collapsed to a few lines when long.
class ProfileBio extends StatefulWidget {
  static const double collapsedHeight = 92;

  final String bio;

  const ProfileBio({super.key, required this.bio});

  static bool isLong(String bio) =>
      bio.length > 280 || '\n'.allMatches(bio).length > 4;

  @override
  State<ProfileBio> createState() => _ProfileBioState();
}

class _ProfileBioState extends State<ProfileBio> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.bio.trim();
    final long = ProfileBio.isLong(text);
    final markdown = SeriesNoteMarkdown(data: text, selectable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (long && !_expanded)
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxHeight: ProfileBio.collapsedHeight,
            ),
            child: ClipRect(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: markdown,
              ),
            ),
          )
        else
          markdown,
        if (long)
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: context.colors.accent,
            ),
            child: Text(
              LocalizationService().translate(
                _expanded ? 'show_less' : 'show_more',
              ),
              style: AppTypography.sans(
                color: context.colors.accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
