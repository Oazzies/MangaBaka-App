import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_series_tile.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/utils/stack_format.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_detail_components.dart';

/// One of the owner's stacks as a row or a grid of covers, opening the stack itself. A spoiler
/// stack stays behind the stack page's spoiler gate for visitors until they reveal it.
class ProfileStackBlock extends StatefulWidget {
  final StackBlock block;
  final ProfileBlockOptions options;

  const ProfileStackBlock({
    super.key,
    required this.block,
    required this.options,
  });

  @override
  State<ProfileStackBlock> createState() => _ProfileStackBlockState();
}

class _ProfileStackBlockState extends State<ProfileStackBlock> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final options = widget.options;
    final stack = block.stack!;
    final rails = options.rails;
    final title = block.heading ?? '';
    final scope = 'profile_${block.id}';
    void open() => StackDetailScreen.open(context, id: stack.id);
    if (stack.isSpoiler && !options.own && !_revealed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rails.heading(context, title, onViewAll: open),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: rails.gutter),
            child: StackSpoilerGate(
              onReveal: () => setState(() => _revealed = true),
            ),
          ),
        ],
      );
    }
    final items = [
      for (final e in block.liveEntries)
        ProfileSeriesItem(
          series: e.series!,
          rank: block.numbered ? e.rank : null,
        ),
    ];
    final description = block.showDescription ? stack.description : null;
    final about = description == null
        ? null
        : SeriesNoteMarkdown(
            data: stackMarkdown(description),
            selectable: false,
            imageBuilder: ProfileBioImage.builder,
          );

    if (block.layout == StackBlockLayout.row) {
      return rails.seriesRow(
        context,
        title: title,
        items: items,
        heroScope: scope,
        description: about,
        onViewAll: open,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rails.heading(context, title, onViewAll: open),
        if (about != null)
          Padding(
            padding: EdgeInsets.fromLTRB(rails.gutter, 0, rails.gutter, 12),
            child: about,
          ),
        rails.seriesGrid(context, items: items, heroScope: scope),
      ],
    );
  }
}
